# [Alien pure view (python) | 19 fns, 0 structs | 0 effectful]
from __future__ import annotations
from typing import Annotated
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
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")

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
    elif al_equal(name, "excl"):
        return 512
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

# Return static AIR data declarations for tracked perm slabs, --lib lifecycle and library-thread state, the Darwin
# futex table, and FFI errors. Static zero-libc ELF builds never reference (or emit) the non-string PAL globals.
def xa_air_rt_pal_data():
    return [
        [sym("data"), "rt_perm_chunk_head", "raw", 0],
        [sym("data"), "rt_lib_lifecycle_lock", "raw", 0],
        [sym("data"), "rt_lib_init_state", "raw", 0],
        [sym("data"), "rt_lib_err_active", "raw", 0],
        [sym("data"), "rt_lib_init_owner", "raw", 0],
        [sym("data"), "rt_lib_tc_count", "raw", 0],
        [sym("data"), "rt_lib_tc_key", "raw", 0],
        [sym("data"), "rt_lib_thr_live", "raw", 0],
        [sym("data"), "rt_lib_stopping", "raw", 0],
        [sym("data"), "rt_pool_stop", "raw", 0],
        [sym("data"), "rt_lib_orphan_msgs", "raw", 0],
        [sym("data"), "rt_has_fsgsbase", "raw", 0],
        [sym("data"), "rt_lib_pool_thr", "bytes", xa_air_rt_pal_zeros(128, None)],
        [sym("data"), "rt_lib_init_errbuf", "bytes", xa_air_rt_pal_zeros(256, None)],
        [sym("data"), "rt_pal_futex_table", "bytes", xa_air_rt_pal_zeros(8192, None)],
        [sym("data"), "rt_d_sym_t", "string", "t"],
        [sym("data"), "rt_d_ffi_generic_err", "string", "Alien runtime error"],
        [sym("data"), "rt_d_ffi_null_ptr", "string", "FFI: null pointer\n"],
        [sym("data"), "rt_d_ffi_int_ovf", "string", "FFI: integer out of range\n"],
        [sym("data"), "rt_d_ffi_cstr_nul", "string", "FFI: string contains interior NUL byte\n"],
        [sym("data"), "rt_d_ffi_cstr_term", "string", "FFI: unterminated C string\n"],
        [sym("data"), "rt_d_ffi_oob", "string", "FFI: length or capacity out of bounds\n"],
        [sym("data"), "rt_d_ffi_not_u8v_or_str", "string", "FFI: expected u8-vec or str\n"],
        [sym("data"), "rt_d_ffi_ptr_ovf", "string", "FFI: pointer arithmetic overflow\n"],
        [sym("data"), "rt_d_lib_init_fail", "string", "alien_lib_init: initialization failed"],
        [
            sym("data"),
            "rt_d_lib_init_reent",
            "string",
            "alien_lib_init: re-entrant call during library initialization"
        ],
        [sym("data"), "rt_d_lib_attach_fail", "string", "alien_lib: thread TC attach failed"],
        [sym("data"), "rt_d_lib_stopping_msg", "string", "alien_lib: library is shutting down"],
        [sym("data"), "rt_d_lib_shutdown_msg", "string", "alien_lib: library has been shut down"]
    ]

# Collect every C symbol named by a call-ext form inside one PAL form tree (explicit worklist, zero recursion).
# Untyped forms carry the symbol at index 1, the `-ty` variants at index 2 after the return type.
def xa_air_rt_pal_ext_names_loop(stk, acc):
    if (stk is None):
        return acc
    else:
        f = head(stk)
        rest = tail(stk)
        if (pairp(f) and symbolp(head(f))):
            hd = str(head(f))
            ext_p = (al_bool((al_len(hd) >= 8)) and (al_equal(al_sub(hd, 0, 8), "call-ext") and pairp(tail(f))))
            nm = (None if (not al_truthy(ext_p)) else (nth(1, f) if stringp(nth(1, f)) else (nth(2, f) if (pairp(tail(tail(f))) and stringp(nth(2, f))) else None)))
            acc2 = (cons(nm, acc) if (stringp(nm) and (xa_air_rt_pal_str_in_p(nm, acc) is None)) else acc)
            return xa_air_rt_pal_ext_names_loop(xa_rev_prepend(tail(f), rest), acc2)
        elif pairp(f):
            return xa_air_rt_pal_ext_names_loop(xa_rev_prepend(f, rest), acc)
        else:
            return xa_air_rt_pal_ext_names_loop(rest, acc)

# Test whether string s occurs in the string list xs.
def xa_air_rt_pal_str_in_p(s, xs):
    if (xs is None):
        return None
    elif al_equal(s, head(xs)):
        return True
    else:
        return xa_air_rt_pal_str_in_p(s, tail(xs))

# Return the deduplicated libc/libSystem symbols the runtime itself imports (every PAL call-ext target): the
# complete set of legitimate non-user external references of a relocatable object, also reserved from export-c.
def xa_air_rt_pal_import_names():
    return xa_air_rt_pal_ext_names_loop(xa_air_rt_pal_routines(), None)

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
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 512], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 2048]]
                        ]
                    ],
                    [
                        sym("aarch64"),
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
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 512], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 128]]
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
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 512], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 128]]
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
                    [sym("if"), [sym("<="), sym("e"), 0], [sym("ret"), 22]],
                    [sym("if"), [sym("=="), sym("e"), 11], [sym("ret"), 35]],
                    [sym("if"), [sym("<"), sym("e"), 35], [sym("ret"), sym("e")]],
                    [sym("if"), [sym("=="), sym("e"), 35], [sym("ret"), 11]],
                    [sym("if"), [sym("=="), sym("e"), 36], [sym("ret"), 115]],
                    [sym("if"), [sym("=="), sym("e"), 37], [sym("ret"), 114]],
                    [sym("if"), [sym("=="), sym("e"), 38], [sym("ret"), 88]],
                    [sym("if"), [sym("=="), sym("e"), 39], [sym("ret"), 89]],
                    [sym("if"), [sym("=="), sym("e"), 40], [sym("ret"), 90]],
                    [sym("if"), [sym("=="), sym("e"), 41], [sym("ret"), 91]],
                    [sym("if"), [sym("=="), sym("e"), 42], [sym("ret"), 92]],
                    [sym("if"), [sym("=="), sym("e"), 43], [sym("ret"), 93]],
                    [sym("if"), [sym("=="), sym("e"), 44], [sym("ret"), 94]],
                    [sym("if"), [sym("=="), sym("e"), 45], [sym("ret"), 95]],
                    [sym("if"), [sym("=="), sym("e"), 47], [sym("ret"), 97]],
                    [sym("if"), [sym("=="), sym("e"), 48], [sym("ret"), 98]],
                    [sym("if"), [sym("=="), sym("e"), 49], [sym("ret"), 99]],
                    [sym("if"), [sym("=="), sym("e"), 50], [sym("ret"), 100]],
                    [sym("if"), [sym("=="), sym("e"), 51], [sym("ret"), 101]],
                    [sym("if"), [sym("=="), sym("e"), 52], [sym("ret"), 102]],
                    [sym("if"), [sym("=="), sym("e"), 53], [sym("ret"), 103]],
                    [sym("if"), [sym("=="), sym("e"), 54], [sym("ret"), 104]],
                    [sym("if"), [sym("=="), sym("e"), 55], [sym("ret"), 105]],
                    [sym("if"), [sym("=="), sym("e"), 56], [sym("ret"), 106]],
                    [sym("if"), [sym("=="), sym("e"), 57], [sym("ret"), 107]],
                    [sym("if"), [sym("=="), sym("e"), 58], [sym("ret"), 108]],
                    [sym("if"), [sym("=="), sym("e"), 59], [sym("ret"), 109]],
                    [sym("if"), [sym("=="), sym("e"), 60], [sym("ret"), 110]],
                    [sym("if"), [sym("=="), sym("e"), 61], [sym("ret"), 111]],
                    [sym("if"), [sym("=="), sym("e"), 62], [sym("ret"), 40]],
                    [sym("if"), [sym("=="), sym("e"), 63], [sym("ret"), 36]],
                    [sym("if"), [sym("=="), sym("e"), 64], [sym("ret"), 112]],
                    [sym("if"), [sym("=="), sym("e"), 65], [sym("ret"), 113]],
                    [sym("if"), [sym("=="), sym("e"), 66], [sym("ret"), 39]],
                    [sym("if"), [sym("=="), sym("e"), 69], [sym("ret"), 122]],
                    [sym("if"), [sym("=="), sym("e"), 70], [sym("ret"), 116]],
                    [sym("if"), [sym("=="), sym("e"), 77], [sym("ret"), 37]],
                    [sym("if"), [sym("=="), sym("e"), 78], [sym("ret"), 38]],
                    [sym("if"), [sym("=="), sym("e"), 84], [sym("ret"), 75]],
                    [sym("if"), [sym("=="), sym("e"), 89], [sym("ret"), 125]],
                    [sym("if"), [sym("=="), sym("e"), 90], [sym("ret"), 43]],
                    [sym("if"), [sym("=="), sym("e"), 91], [sym("ret"), 42]],
                    [sym("if"), [sym("=="), sym("e"), 92], [sym("ret"), 84]],
                    [sym("if"), [sym("=="), sym("e"), 94], [sym("ret"), 74]],
                    [sym("if"), [sym("=="), sym("e"), 96], [sym("ret"), 61]],
                    [sym("if"), [sym("=="), sym("e"), 100], [sym("ret"), 71]],
                    [sym("if"), [sym("=="), sym("e"), 101], [sym("ret"), 62]],
                    [sym("if"), [sym("=="), sym("e"), 102], [sym("ret"), 95]],
                    [sym("ret"), 5]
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
                [
                    sym("android"),
                    [
                        sym("let"),
                        [[sym("ep"), sym("i64"), [sym("call-ext-raw"), "__errno", 0]]],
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
                            [sym("ret"), [sym("-"), 0, [sym("if"), [sym("<="), sym("e"), 0], 22, sym("e")]]]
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
                [
                    sym("android"),
                    [
                        sym("let"),
                        [[sym("ep"), sym("i64"), [sym("call-ext-raw"), "__errno", 0]]],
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
                            [sym("ret"), [sym("-"), 0, [sym("if"), [sym("<="), sym("e"), 0], 22, sym("e")]]]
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
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "munmap", 0, sym("addr"), sym("sz")]]
                                ]
                            ]
                        ],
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
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "munmap", 0, sym("addr"), sym("sz")]]
                                ]
                            ]
                        ],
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
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [
                                        sym("trunc"),
                                        sym("i32"),
                                        [sym("call-ext-raw"), "mprotect", 0, sym("addr"), sym("sz"), sym("prot")]
                                    ]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("mprotect"), sym("addr"), sym("sz"), sym("prot")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_madvise",
            [[sym("addr"), sym("i64")], [sym("sz"), sym("i64")], [sym("advice"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [sym("apple"), [sym("ret"), 0]],
                [sym("windows"), [sym("ret"), 0]],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("madvise"), sym("addr"), sym("sz"), sym("advice")]]]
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
                [sym("ios-sim"), [sym("ret")]],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_jit_alloc",
            [[sym("sz"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("darwin"),
                    [
                        sym("let"),
                        [[sym("m"), sym("i64"), [sym("call-ext-raw"), "mmap", 0, 0, sym("sz"), 7, 6146, -1, 0]]],
                        [sym("if"), [sym("=="), sym("m"), -1], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), sym("m")]
                    ]
                ],
                [sym("ios"), [sym("ret"), -38]],
                [sym("ios-sim"), [sym("ret"), -38]],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("mmap"), 0, sym("sz"), 7, 34, -1, 0]]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_jit_write_protect",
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
                [sym("ios-sim"), [sym("ret")]],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_jit_icache_invalidate",
            [[sym("addr"), sym("i64")], [sym("sz"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [sym("darwin"), [sym("call-ext-raw-void"), "sys_icache_invalidate", 0, sym("addr"), sym("sz")]],
                [sym("ios"), [sym("ret")]],
                [sym("ios-sim"), [sym("ret")]],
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
                            [
                                [
                                    sym("fd"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "open", 2, sym("path"), sym("os_fl"), sym("mode")]]
                                    ]
                                ]
                            ],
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
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [sym("sext"), sym("i64"), [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "close", 0, sym("fd")]]]
                            ]
                        ],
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
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "lstat", 0, sym("path"), sym("sb_i")]]
                                    ],
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "stat", 0, sym("path"), sym("sb_i")]]
                                    ]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [
                            sym("let*"),
                            [
                                [sym("sbp"), sym("ptr"), [sym("i64->ptr"), sym("sb_i")]],
                                [sym("out"), sym("ptr"), [sym("i64->ptr"), sym("out_i")]],
                                [sym("sdev"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("sbp"), 0]]]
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
                            [sym("store"), sym("i64"), sym("out"), 32, [sym("load"), sym("i64"), sym("sbp"), 8]],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("out"),
                                40,
                                [
                                    sym("or"),
                                    [sym("shl"), [sym("and"), [sym("shr"), sym("sdev"), 24], 255], 32],
                                    [sym("and"), sym("sdev"), 16777215]
                                ]
                            ],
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
                            [sym("store"), sym("i64"), sym("out"), 32, [sym("load"), sym("i64"), sym("tmp"), 24]],
                            [sym("store"), sym("i64"), sym("out"), 40, [sym("load"), sym("i64"), sym("tmp"), 32]],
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
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "fstat", 0, sym("fd"), sym("sb_i")]]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [
                            sym("let*"),
                            [
                                [sym("sbp"), sym("ptr"), [sym("i64->ptr"), sym("sb_i")]],
                                [sym("out"), sym("ptr"), [sym("i64->ptr"), sym("out_i")]],
                                [sym("sdev"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("sbp"), 0]]]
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
                            [sym("store"), sym("i64"), sym("out"), 32, [sym("load"), sym("i64"), sym("sbp"), 8]],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("out"),
                                40,
                                [
                                    sym("or"),
                                    [sym("shl"), [sym("and"), [sym("shr"), sym("sdev"), 24], 255], 32],
                                    [sym("and"), sym("sdev"), 16777215]
                                ]
                            ],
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
                            [sym("store"), sym("i64"), sym("out"), 32, [sym("load"), sym("i64"), sym("tmp"), 24]],
                            [sym("store"), sym("i64"), sym("out"), 40, [sym("load"), sym("i64"), sym("tmp"), 32]],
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
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "mkdir", 0, sym("path"), sym("mode")]]
                                ]
                            ]
                        ],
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
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "unlink", 0, sym("path")]]
                                ]
                            ]
                        ],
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
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "rename", 0, sym("src"), sym("dst")]]
                                ]
                            ]
                        ],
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
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "chmod", 0, sym("path"), sym("mode")]]
                                ]
                            ]
                        ],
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
                        [
                            [
                                sym("fl"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "fcntl", 2, sym("fd"), 3]]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("fl"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("nfl"),
                                    sym("i64"),
                                    [sym("if"), [sym("!="), sym("on"), 0], [sym("or"), sym("fl"), 4], [sym("and"), sym("fl"), -5]]
                                ],
                                [
                                    sym("rc"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "fcntl", 2, sym("fd"), 4, sym("nfl")]]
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
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "fcntl", 2, sym("fd"), 2, 1]]
                                ]
                            ]
                        ],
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
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "clock_gettime", 0, 6, sym("ts_i")]]
                                ]
                            ]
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
                            [
                                [
                                    sym("rc"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "nanosleep", 0, sym("ts_i"), 0]]
                                    ]
                                ]
                            ],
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
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pipe", 0, sym("fds_ptr")]]
                                ]
                            ]
                        ],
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
                            [
                                [
                                    sym("rc"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [
                                            sym("trunc"),
                                            sym("i32"),
                                            [sym("call-ext-raw"), "_NSGetExecutablePath", 0, sym("buf"), sym("sz_i")]
                                        ]
                                    ]
                                ]
                            ],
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
                [sym("ios-sim"), [sym("ret"), -38]],
                [sym("portable"), [sym("ret"), -38]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_dir_list",
            [[sym("path_cstr"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("dirp"), sym("i64"), [sym("call-ext-raw"), "opendir", 0, sym("path_cstr")]]],
                        [sym("if"), [sym("=="), sym("dirp"), 0], [sym("ret"), [None]]],
                        [
                            sym("let"),
                            [
                                [sym("buf"), sym("i64"), [sym("sys"), sym("mmap"), 0, 65536, 3, 34, -1, 0]],
                                [sym("cap"), sym("i64"), 65536],
                                [sym("used"), sym("i64"), 0],
                                [sym("oom"), sym("i64"), 0]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("buf"), 0], [sym("u>"), sym("buf"), -4096]],
                                [
                                    sym("progn"),
                                    [sym("call-ext-raw-void"), "closedir", 0, sym("dirp")],
                                    [sym("call-void"), "rt_gc_oom"],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("while"),
                                [sym("=="), 1, 1],
                                [
                                    sym("let"),
                                    [[sym("ent"), sym("i64"), [sym("call-ext-raw"), "readdir", 0, sym("dirp")]]],
                                    [sym("if"), [sym("=="), sym("ent"), 0], [sym("break")]],
                                    [
                                        sym("let*"),
                                        [
                                            [
                                                sym("namlen"),
                                                sym("i64"),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("ent")], 18]]
                                            ],
                                            [sym("name_p"), sym("i64"), [sym("+"), sym("ent"), 21]],
                                            [sym("skip"), sym("i64"), 0]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("namlen"), 1],
                                            [
                                                sym("if"),
                                                [
                                                    sym("=="),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 0]],
                                                    46
                                                ],
                                                [sym("set!"), sym("skip"), 1]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("namlen"), 2],
                                            [
                                                sym("if"),
                                                [
                                                    sym("and"),
                                                    [
                                                        sym("=="),
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 0]],
                                                        46
                                                    ],
                                                    [
                                                        sym("=="),
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 1]],
                                                        46
                                                    ]
                                                ],
                                                [sym("set!"), sym("skip"), 1]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("skip"), 0],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("if"),
                                                    [sym("u>"), [sym("+"), [sym("+"), sym("used"), sym("namlen")], 2], sym("cap")],
                                                    [
                                                        sym("let"),
                                                        [[sym("nb"), sym("i64"), [sym("sys"), sym("mmap"), 0, [sym("shl"), sym("cap"), 1], 3, 34, -1, 0]]],
                                                        [
                                                            sym("if"),
                                                            [sym("or"), [sym("<="), sym("nb"), 0], [sym("u>"), sym("nb"), -4096]],
                                                            [sym("progn"), [sym("set!"), sym("oom"), 1], [sym("break")]]
                                                        ],
                                                        [sym("memcpy"), [sym("i64->ptr"), sym("nb")], [sym("i64->ptr"), sym("buf")], sym("used")],
                                                        [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                                        [sym("set!"), sym("buf"), sym("nb")],
                                                        [sym("set!"), sym("cap"), [sym("shl"), sym("cap"), 1]]
                                                    ]
                                                ],
                                                [
                                                    sym("store"),
                                                    sym("i16"),
                                                    [sym("i64->ptr"), [sym("+"), sym("buf"), sym("used")]],
                                                    0,
                                                    [sym("trunc"), sym("i16"), sym("namlen")]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym(">"), sym("namlen"), 0],
                                                    [
                                                        sym("memcpy"),
                                                        [sym("i64->ptr"), [sym("+"), [sym("+"), sym("buf"), sym("used")], 2]],
                                                        [sym("i64->ptr"), sym("name_p")],
                                                        sym("namlen")
                                                    ]
                                                ],
                                                [sym("set!"), sym("used"), [sym("+"), [sym("+"), sym("used"), sym("namlen")], 2]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("call-ext-raw-void"), "closedir", 0, sym("dirp")],
                            [
                                sym("if"),
                                [sym("!="), sym("oom"), 0],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                    [sym("call-void"), "rt_gc_oom"],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("let"),
                                [
                                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                    [sym("acc"), sym("val"), [None]],
                                    [sym("off"), sym("i64"), 0]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, sym("buf")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, sym("cap")],
                                [
                                    sym("while"),
                                    [sym("<"), sym("off"), sym("used")],
                                    [
                                        sym("let*"),
                                        [
                                            [
                                                sym("nl"),
                                                sym("i64"),
                                                [
                                                    sym("zext"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("buf"), sym("off")]], 0]
                                                ]
                                            ],
                                            [sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("nl")]],
                                            [sym("dst"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym(">"), sym("nl"), 0],
                                            [
                                                sym("memcpy"),
                                                [sym("i64->ptr"), sym("dst")],
                                                [sym("i64->ptr"), [sym("+"), [sym("+"), sym("buf"), sym("off")], 2]],
                                                sym("nl")
                                            ]
                                        ],
                                        [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("s"), sym("acc")]],
                                        [sym("set!"), sym("off"), [sym("+"), [sym("+"), sym("off"), sym("nl")], 2]]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 0],
                                [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                [sym("ret"), sym("acc")]
                            ]
                        ]
                    ]
                ],
                [sym("portable"), [sym("ret"), [None]]]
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
                                    sym("sext"),
                                    sym("i64"),
                                    [
                                        sym("trunc"),
                                        sym("i32"),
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
                [sym("ios-sim"), [sym("ret"), -38]],
                [sym("portable"), [sym("ret"), -38]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_spawn_exec",
            [
                [sym("path"), sym("i64")],
                [sym("argv"), sym("i64")],
                [sym("envp"), sym("i64")],
                [sym("in_fd"), sym("i64")],
                [sym("out_fd"), sym("i64")],
                [sym("err_fd"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("darwin"),
                    [
                        sym("let*"),
                        [
                            [sym("attr_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                            [sym("fa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                            [sym("sigset_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                            [sym("pid_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                            [
                                sym("rc1"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "posix_spawnattr_init", 0, sym("attr_i")]]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("rc1"), 0],
                            [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("rc1")]]]
                        ],
                        [sym("call-ext-raw-void"), "posix_spawnattr_setflags", 0, sym("attr_i"), 16388],
                        [
                            sym("store"),
                            sym("i32"),
                            [sym("i64->ptr"), sym("sigset_i")],
                            0,
                            [sym("trunc"), sym("i32"), 16781312]
                        ],
                        [sym("call-ext-raw-void"), "posix_spawnattr_setsigdefault", 0, sym("attr_i"), sym("sigset_i")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("rc2"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "posix_spawn_file_actions_init", 0, sym("fa_i")]]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("rc2"), 0],
                                [
                                    sym("progn"),
                                    [sym("call-ext-raw-void"), "posix_spawnattr_destroy", 0, sym("attr_i")],
                                    [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("rc2")]]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym(">="), sym("in_fd"), 0], [sym("!="), sym("in_fd"), 0]],
                                [sym("call-ext-raw-void"), "posix_spawn_file_actions_adddup2", 0, sym("fa_i"), sym("in_fd"), 0],
                                [sym("call-ext-raw-void"), "posix_spawn_file_actions_addinherit_np", 0, sym("fa_i"), 0]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym(">="), sym("out_fd"), 0], [sym("!="), sym("out_fd"), 1]],
                                [sym("call-ext-raw-void"), "posix_spawn_file_actions_adddup2", 0, sym("fa_i"), sym("out_fd"), 1],
                                [sym("call-ext-raw-void"), "posix_spawn_file_actions_addinherit_np", 0, sym("fa_i"), 1]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym(">="), sym("err_fd"), 0], [sym("!="), sym("err_fd"), 2]],
                                [sym("call-ext-raw-void"), "posix_spawn_file_actions_adddup2", 0, sym("fa_i"), sym("err_fd"), 2],
                                [sym("call-ext-raw-void"), "posix_spawn_file_actions_addinherit_np", 0, sym("fa_i"), 2]
                            ],
                            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("pid_i")], 0, [sym("trunc"), sym("i32"), 0]],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("rc3"),
                                        sym("i64"),
                                        [
                                            sym("sext"),
                                            sym("i64"),
                                            [
                                                sym("trunc"),
                                                sym("i32"),
                                                [
                                                    sym("call-ext-raw"),
                                                    "posix_spawn",
                                                    0,
                                                    sym("pid_i"),
                                                    sym("path"),
                                                    sym("fa_i"),
                                                    sym("attr_i"),
                                                    sym("argv"),
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("envp"), 0],
                                                        sym("envp"),
                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("call-ext-raw"), "_NSGetEnviron", 0]], 0]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("call-ext-raw-void"), "posix_spawn_file_actions_destroy", 0, sym("fa_i")],
                                [sym("call-ext-raw-void"), "posix_spawnattr_destroy", 0, sym("attr_i")],
                                [
                                    sym("if"),
                                    [sym("!="), sym("rc3"), 0],
                                    [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("rc3")]]]
                                ],
                                [
                                    sym("ret"),
                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("pid_i")], 0]]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("ios"), [sym("ret"), -38]],
                [sym("ios-sim"), [sym("ret"), -38]],
                [sym("portable"), [sym("ret"), -38]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_spawn_exec_search",
            [
                [sym("cmd"), sym("i64")],
                [sym("argv"), sym("i64")],
                [sym("envp"), sym("i64")],
                [sym("in_fd"), sym("i64")],
                [sym("out_fd"), sym("i64")],
                [sym("err_fd"), sym("i64")]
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
                            [sym("clen"), sym("i64"), 0],
                            [sym("has_slash"), sym("i64"), 0],
                            [sym("pid"), sym("i64"), -2],
                            [sym("k"), sym("i64"), 0],
                            [sym("pbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512]]],
                            [sym("st_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 160]]]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("clen"), 4096],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("c"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cmd")], sym("clen")]]
                                    ]
                                ],
                                [sym("if"), [sym("=="), sym("c"), 0], [sym("break")]],
                                [sym("if"), [sym("=="), sym("c"), 47], [sym("set!"), sym("has_slash"), 1]]
                            ],
                            [sym("set!"), sym("clen"), [sym("+"), sym("clen"), 1]]
                        ],
                        [sym("if"), [sym("=="), sym("clen"), 0], [sym("ret"), -2]],
                        [
                            sym("if"),
                            [sym("!="), sym("has_slash"), 0],
                            [
                                sym("tailcall"),
                                "rt_pal_spawn_exec",
                                sym("cmd"),
                                sym("argv"),
                                sym("envp"),
                                sym("in_fd"),
                                sym("out_fd"),
                                sym("err_fd")
                            ]
                        ],
                        [sym("if"), [sym(">="), sym("clen"), 480], [sym("ret"), -36]],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), 3],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("pv"),
                                        sym("val"),
                                        [
                                            sym("if"),
                                            [sym("=="), sym("k"), 0],
                                            [sym("data"), "rt_d_w1s_usrbin"],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("k"), 1],
                                                [sym("data"), "rt_d_w1s_bin"],
                                                [sym("data"), "rt_d_w1s_usrlocbin"]
                                            ]
                                        ]
                                    ],
                                    [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("pv")], 2]],
                                    [sym("pl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8]]
                                ],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), sym("pbuf")],
                                    [sym("i64->ptr"), [sym("+"), sym("po"), 16]],
                                    sym("pl")
                                ],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), [sym("+"), sym("pbuf"), sym("pl")]],
                                    [sym("i64->ptr"), sym("cmd")],
                                    [sym("+"), sym("clen"), 1]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("=="),
                                        [
                                            sym("sext"),
                                            sym("i64"),
                                            [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "stat", 0, sym("pbuf"), sym("st_buf")]]
                                        ],
                                        0
                                    ],
                                    [
                                        sym("progn"),
                                        [
                                            sym("set!"),
                                            sym("pid"),
                                            [
                                                sym("call"),
                                                "rt_pal_spawn_exec",
                                                sym("pbuf"),
                                                sym("argv"),
                                                sym("envp"),
                                                sym("in_fd"),
                                                sym("out_fd"),
                                                sym("err_fd")
                                            ]
                                        ],
                                        [sym("break")]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                        ],
                        [sym("ret"), sym("pid")]
                    ]
                ],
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
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [
                                        sym("trunc"),
                                        sym("i32"),
                                        [sym("call-ext-raw"), "pthread_create", 0, sym("out_tid"), 0, sym("fn_ptr"), sym("arg")]
                                    ]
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
            "rt_pal_spawn_thread",
            [
                [sym("entry"), sym("i64")],
                [sym("arg"), sym("i64")],
                [sym("sbase"), sym("i64")],
                [sym("ssz"), sym("i64")],
                [sym("tc"), sym("i64")],
                [sym("counted"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("static"),
                    [
                        sym("tailcall"),
                        "rt_clone_thread",
                        sym("entry"),
                        sym("arg"),
                        [sym("+"), sym("sbase"), [sym("-"), sym("ssz"), 16]],
                        sym("tc")
                    ]
                ],
                [
                    sym("linux"),
                    [
                        sym("let*"),
                        [
                            [sym("desc"), sym("i64"), [sym("+"), sym("sbase"), [sym("-"), sym("ssz"), 64]]],
                            [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("desc")]],
                            [sym("attr_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]],
                            [sym("hout_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]
                        ],
                        [sym("store"), sym("i64"), sym("dp"), 0, sym("entry")],
                        [sym("store"), sym("i64"), sym("dp"), 8, sym("arg")],
                        [sym("store"), sym("i64"), sym("dp"), 16, sym("tc")],
                        [sym("store"), sym("i64"), sym("dp"), 24, [sym("tc-load"), sym("ffi-host-gs")]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("hout_i")], 0, 0],
                        [
                            sym("let"),
                            [
                                [
                                    sym("arc"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_attr_init", 0, sym("attr_i")]]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("arc"), 0],
                                [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("arc")]]]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("src"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [
                                            sym("trunc"),
                                            sym("i32"),
                                            [
                                                sym("call-ext-raw"),
                                                "pthread_attr_setstack",
                                                0,
                                                sym("attr_i"),
                                                [sym("+"), sym("sbase"), 4096],
                                                [sym("-"), sym("ssz"), 4160]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("src"), 0],
                                [
                                    sym("progn"),
                                    [sym("call-ext-raw-void"), "pthread_attr_destroy", 0, sym("attr_i")],
                                    [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("src")]]]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("counted"), 0],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0, 1]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("crc"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [
                                            sym("trunc"),
                                            sym("i32"),
                                            [
                                                sym("call-ext-raw"),
                                                "pthread_create",
                                                0,
                                                sym("hout_i"),
                                                sym("attr_i"),
                                                [sym("sym-addr"), "rt_thr_pthread_start"],
                                                sym("desc")
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("call-ext-raw-void"), "pthread_attr_destroy", 0, sym("attr_i")],
                            [
                                sym("if"),
                                [sym("!="), sym("crc"), 0],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("!="), sym("counted"), 0],
                                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0, -1]
                                    ],
                                    [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("crc")]]]
                                ]
                            ],
                            [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hout_i")], 0]]
                        ]
                    ]
                ],
                [
                    sym("android"),
                    [
                        sym("let*"),
                        [
                            [sym("hout_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                            [
                                sym("lib_p"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("!="), sym("counted"), 0],
                                        [
                                            sym("!="),
                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0],
                                            0
                                        ]
                                    ],
                                    1,
                                    0
                                ]
                            ],
                            [sym("rc"), sym("i64"), 0]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("hout_i")], 0, 0],
                        [
                            sym("set!"),
                            sym("rc"),
                            [
                                sym("call"),
                                "rt_pal_thread_spawn_tc_opts",
                                sym("entry"),
                                sym("arg"),
                                sym("tc"),
                                sym("hout_i"),
                                sym("lib_p"),
                                sym("lib_p")
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("ret"), sym("rc")]],
                        [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hout_i")], 0]]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("tailcall"),
                        "rt_clone_thread",
                        sym("entry"),
                        sym("arg"),
                        [sym("+"), sym("sbase"), [sym("-"), sym("ssz"), 16]],
                        sym("tc")
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_thread_handle",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [sym("static"), [sym("ret"), [sym("sys"), sym("gettid")]]],
                [sym("linux"), [sym("ret"), [sym("call-ext-raw"), "pthread_self", 0]]],
                [
                    sym("apple"),
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0],
                            0
                        ],
                        [sym("ret"), [sym("or"), [sym("call-ext-raw"), "pthread_self", 0], [sym("shl"), 1, 63]]]
                    ],
                    [sym("ret"), 0]
                ],
                [
                    sym("android"),
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0],
                            0
                        ],
                        [sym("ret"), [sym("or"), [sym("call-ext-raw"), "pthread_self", 0], [sym("shl"), 1, 63]]]
                    ],
                    [sym("ret"), 0]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("gettid")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_thread_tryjoin",
            [[sym("h"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [sym("static"), [sym("ret"), 0]],
                [
                    sym("linux"),
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [
                                sym("sext"),
                                sym("i64"),
                                [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_tryjoin_np", 0, sym("h"), 0]]
                            ],
                            0
                        ],
                        [sym("ret"), 1]
                    ],
                    [sym("ret"), 0]
                ],
                [sym("portable"), [sym("ret"), 0]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_thread_join",
            [[sym("h"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("linux"),
                    [sym("if"), [sym("!="), sym("h"), 0], [sym("call-ext-raw-void"), "pthread_join", 0, sym("h"), 0]],
                    [sym("ret")]
                ],
                [
                    sym("android"),
                    [
                        sym("if"),
                        [sym("<"), sym("h"), 0],
                        [
                            sym("progn"),
                            [sym("call-ext-raw-void"), "pthread_join", 0, [sym("and"), sym("h"), 9223372036854775807], 0],
                            [sym("ret")]
                        ]
                    ],
                    [sym("if"), [sym("!="), sym("h"), 0], [sym("call-ext-raw-void"), "pthread_join", 0, sym("h"), 0]],
                    [sym("ret")]
                ],
                [
                    sym("apple"),
                    [
                        sym("if"),
                        [sym("<"), sym("h"), 0],
                        [sym("call-ext-raw-void"), "pthread_join", 0, [sym("and"), sym("h"), 9223372036854775807], 0]
                    ],
                    [sym("ret")]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_pthread_trampoline_prep",
            [[sym("pkt"), sym("i64")], [sym("out_buf"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let*"),
                        [
                            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("pkt")]],
                            [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("out_buf")]],
                            [sym("entry_fn"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 0]],
                            [sym("arg"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 8]],
                            [sym("tc"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 16]]
                        ],
                        [sym("call-ext-raw-void"), "free", 0, sym("pkt")],
                        [sym("store"), sym("i64"), sym("op"), 0, sym("entry_fn")],
                        [sym("store"), sym("i64"), sym("op"), 8, sym("arg")],
                        [sym("store"), sym("i64"), sym("op"), 16, sym("tc")],
                        [sym("store"), sym("i64"), sym("op"), 24, 0],
                        [
                            sym("let"),
                            [[sym("slim"), sym("i64"), [sym("call"), "rt_pal_stack_limit_raw"]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 504]], 0, sym("slim")]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70072]], 0, 1],
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0],
                                1
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("key"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0]
                                    ]
                                ],
                                [sym("call-ext-raw-void"), "pthread_setspecific", 0, sym("key"), sym("tc")],
                                [sym("store"), sym("i64"), sym("op"), 24, 1]
                            ]
                        ],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("android"),
                    [
                        sym("let*"),
                        [
                            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("pkt")]],
                            [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("out_buf")]],
                            [sym("entry_fn"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 0]],
                            [sym("arg"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 8]],
                            [sym("tc"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 16]]
                        ],
                        [sym("call-ext-raw-void"), "free", 0, sym("pkt")],
                        [sym("store"), sym("i64"), sym("op"), 0, sym("entry_fn")],
                        [sym("store"), sym("i64"), sym("op"), 8, sym("arg")],
                        [sym("store"), sym("i64"), sym("op"), 16, sym("tc")],
                        [sym("store"), sym("i64"), sym("op"), 24, 0],
                        [
                            sym("let"),
                            [[sym("slim"), sym("i64"), [sym("call"), "rt_pal_stack_limit_raw"]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 504]], 0, sym("slim")]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70072]], 0, 1],
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0],
                                1
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("key"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0]
                                    ]
                                ],
                                [sym("call-ext-raw-void"), "pthread_setspecific", 0, sym("key"), sym("tc")],
                                [sym("store"), sym("i64"), sym("op"), 24, 1]
                            ]
                        ],
                        [sym("ret")]
                    ]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_pthread_trampoline_fini",
            [[sym("tls_bound"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("if"),
                        [sym("!="), sym("tls_bound"), 0],
                        [
                            sym("let"),
                            [
                                [
                                    sym("key"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0]
                                ]
                            ],
                            [sym("call-ext-raw-void"), "pthread_setspecific", 0, sym("key"), 0]
                        ]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("android"),
                    [
                        sym("if"),
                        [sym("!="), sym("tls_bound"), 0],
                        [
                            sym("let"),
                            [
                                [
                                    sym("key"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0]
                                ]
                            ],
                            [sym("call-ext-raw-void"), "pthread_setspecific", 0, sym("key"), 0]
                        ]
                    ],
                    [sym("ret")]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_pthread_trampoline",
            [[sym("pkt"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("apple"), [sym("call-ext-raw-void"), "abort", 0], [sym("ret"), 0]],
                [sym("android"), [sym("call-ext-raw-void"), "abort", 0], [sym("ret"), 0]],
                [sym("portable"), [sym("ret"), 0]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_thread_spawn_tc_opts",
            [
                [sym("entry_fn"), sym("i64")],
                [sym("arg"), sym("i64")],
                [sym("tc"), sym("i64")],
                [sym("out_tid"), sym("i64")],
                [sym("joinable"), sym("i64")],
                [sym("counted"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("=="), sym("entry_fn"), [sym("sym-addr"), "rt_pal_pthread_trampoline_prep"]],
                            [sym("=="), sym("entry_fn"), [sym("sym-addr"), "rt_pal_pthread_trampoline_fini"]]
                        ],
                        [sym("ret"), -22]
                    ],
                    [
                        sym("let"),
                        [[sym("pkt"), sym("i64"), [sym("call-ext-raw"), "malloc", 0, 32]]],
                        [sym("if"), [sym("=="), sym("pkt"), 0], [sym("ret"), -12]],
                        [
                            sym("let"),
                            [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("pkt")]]],
                            [sym("store"), sym("i64"), sym("pp"), 0, sym("entry_fn")],
                            [sym("store"), sym("i64"), sym("pp"), 8, sym("arg")],
                            [sym("store"), sym("i64"), sym("pp"), 16, sym("tc")],
                            [sym("store"), sym("i64"), sym("pp"), 24, 0]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("attr_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 64]]],
                                [
                                    sym("rc1"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_attr_init", 0, sym("attr_i")]]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("rc1"), 0],
                                [
                                    sym("progn"),
                                    [sym("call-ext-raw-void"), "free", 0, sym("pkt")],
                                    [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("rc1")]]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("joinable"), 0],
                                [sym("call-ext-raw-void"), "pthread_attr_setdetachstate", 0, sym("attr_i"), 2]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("rc2"),
                                        sym("i64"),
                                        [
                                            sym("sext"),
                                            sym("i64"),
                                            [
                                                sym("trunc"),
                                                sym("i32"),
                                                [sym("call-ext-raw"), "pthread_attr_setstacksize", 0, sym("attr_i"), 8388608]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("rc2"), 0],
                                    [
                                        sym("progn"),
                                        [sym("call-ext-raw-void"), "pthread_attr_destroy", 0, sym("attr_i")],
                                        [sym("call-ext-raw-void"), "free", 0, sym("pkt")],
                                        [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("rc2")]]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("counted"), 0],
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0, 1]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("rc3"),
                                            sym("i64"),
                                            [
                                                sym("sext"),
                                                sym("i64"),
                                                [
                                                    sym("trunc"),
                                                    sym("i32"),
                                                    [
                                                        sym("call-ext-raw"),
                                                        "pthread_create",
                                                        0,
                                                        sym("out_tid"),
                                                        sym("attr_i"),
                                                        [sym("sym-addr"), "rt_pal_pthread_trampoline"],
                                                        sym("pkt")
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("call-ext-raw-void"), "pthread_attr_destroy", 0, sym("attr_i")],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("rc3"), 0],
                                        [
                                            sym("progn"),
                                            [
                                                sym("if"),
                                                [sym("!="), sym("counted"), 0],
                                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0, -1]
                                            ],
                                            [sym("call-ext-raw-void"), "free", 0, sym("pkt")],
                                            [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("rc3")]]]
                                        ]
                                    ],
                                    [sym("ret"), 0]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("android"),
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("=="), sym("entry_fn"), [sym("sym-addr"), "rt_pal_pthread_trampoline_prep"]],
                            [sym("=="), sym("entry_fn"), [sym("sym-addr"), "rt_pal_pthread_trampoline_fini"]]
                        ],
                        [sym("ret"), -22]
                    ],
                    [
                        sym("let"),
                        [[sym("pkt"), sym("i64"), [sym("call-ext-raw"), "malloc", 0, 32]]],
                        [sym("if"), [sym("=="), sym("pkt"), 0], [sym("ret"), -12]],
                        [
                            sym("let"),
                            [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("pkt")]]],
                            [sym("store"), sym("i64"), sym("pp"), 0, sym("entry_fn")],
                            [sym("store"), sym("i64"), sym("pp"), 8, sym("arg")],
                            [sym("store"), sym("i64"), sym("pp"), 16, sym("tc")],
                            [sym("store"), sym("i64"), sym("pp"), 24, 0]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("attr_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 64]]],
                                [
                                    sym("rc1"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_attr_init", 0, sym("attr_i")]]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("rc1"), 0],
                                [
                                    sym("progn"),
                                    [sym("call-ext-raw-void"), "free", 0, sym("pkt")],
                                    [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("rc1")]]]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), sym("joinable"), 0],
                                    [sym("!="), sym("entry_fn"), [sym("sym-addr"), "rt_pool_worker_entry"]]
                                ],
                                [sym("call-ext-raw-void"), "pthread_attr_setdetachstate", 0, sym("attr_i"), 1]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("rc2"),
                                        sym("i64"),
                                        [
                                            sym("sext"),
                                            sym("i64"),
                                            [
                                                sym("trunc"),
                                                sym("i32"),
                                                [sym("call-ext-raw"), "pthread_attr_setstacksize", 0, sym("attr_i"), 8388608]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("rc2"), 0],
                                    [
                                        sym("progn"),
                                        [sym("call-ext-raw-void"), "pthread_attr_destroy", 0, sym("attr_i")],
                                        [sym("call-ext-raw-void"), "free", 0, sym("pkt")],
                                        [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("rc2")]]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("counted"), 0],
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0, 1]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("rc3"),
                                            sym("i64"),
                                            [
                                                sym("sext"),
                                                sym("i64"),
                                                [
                                                    sym("trunc"),
                                                    sym("i32"),
                                                    [
                                                        sym("call-ext-raw"),
                                                        "pthread_create",
                                                        0,
                                                        sym("out_tid"),
                                                        sym("attr_i"),
                                                        [sym("sym-addr"), "rt_pal_pthread_trampoline"],
                                                        sym("pkt")
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("call-ext-raw-void"), "pthread_attr_destroy", 0, sym("attr_i")],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("rc3"), 0],
                                        [
                                            sym("progn"),
                                            [
                                                sym("if"),
                                                [sym("!="), sym("counted"), 0],
                                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0, -1]
                                            ],
                                            [sym("call-ext-raw-void"), "free", 0, sym("pkt")],
                                            [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("rc3")]]]
                                        ]
                                    ],
                                    [sym("ret"), 0]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("portable"), [sym("ret"), -38]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_thread_spawn_tc",
            [
                [sym("entry_fn"), sym("i64")],
                [sym("arg"), sym("i64")],
                [sym("tc"), sym("i64")],
                [sym("out_tid"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("tailcall"),
                "rt_pal_thread_spawn_tc_opts",
                sym("entry_fn"),
                sym("arg"),
                sym("tc"),
                sym("out_tid"),
                0,
                0
            ]
        ],
        [
            sym("routine"),
            "rt_pal_thread_spawn_tc_lib",
            [
                [sym("entry_fn"), sym("i64")],
                [sym("arg"), sym("i64")],
                [sym("tc"), sym("i64")],
                [sym("out_tid"), sym("i64")],
                [sym("counted"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0],
                            0
                        ],
                        [
                            sym("tailcall"),
                            "rt_pal_thread_spawn_tc_opts",
                            sym("entry_fn"),
                            sym("arg"),
                            sym("tc"),
                            sym("out_tid"),
                            1,
                            sym("counted")
                        ]
                    ],
                    [
                        sym("tailcall"),
                        "rt_pal_thread_spawn_tc_opts",
                        sym("entry_fn"),
                        sym("arg"),
                        sym("tc"),
                        sym("out_tid"),
                        0,
                        0
                    ]
                ],
                [sym("portable"), [sym("ret"), -38]]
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
                            [
                                sym("_rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_threadid_np", 0, 0, sym("tid_i")]]
                                ]
                            ]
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
                            [
                                sym("rc1"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [
                                        sym("trunc"),
                                        sym("i32"),
                                        [sym("call-ext-raw"), "pthread_getattr_np", 0, sym("self"), sym("attr_i")]
                                    ]
                                ]
                            ]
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
                                        [
                                            sym("sext"),
                                            sym("i64"),
                                            [
                                                sym("trunc"),
                                                sym("i32"),
                                                [sym("call-ext-raw"), "pthread_attr_getstack", 0, sym("attr_i"), sym("addr_i"), sym("sz_i")]
                                            ]
                                        ]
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
                                    [
                                        sym("rc1"),
                                        sym("i64"),
                                        [
                                            sym("sext"),
                                            sym("i64"),
                                            [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_mutex_init", 0, sym("b"), 0]]
                                        ]
                                    ]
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
                                    [
                                        [
                                            sym("rc2"),
                                            sym("i64"),
                                            [
                                                sym("sext"),
                                                sym("i64"),
                                                [
                                                    sym("trunc"),
                                                    sym("i32"),
                                                    [sym("call-ext-raw"), "pthread_cond_init", 0, [sym("+"), sym("b"), 64], 0]
                                                ]
                                            ]
                                        ]
                                    ],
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
                            [
                                sym("rc_lk"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_mutex_lock", 0, sym("b")]]
                                ]
                            ]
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
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [
                                            sym("trunc"),
                                            sym("i32"),
                                            [sym("call-ext-raw"), "pthread_cond_wait", 0, [sym("+"), sym("b"), 64], sym("b")]
                                        ]
                                    ]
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
                                            sym("sext"),
                                            sym("i64"),
                                            [
                                                sym("trunc"),
                                                sym("i32"),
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
                            [
                                sym("rc_lk"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_mutex_lock", 0, sym("b")]]
                                ]
                            ]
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
                                        sym("sext"),
                                        sym("i64"),
                                        [
                                            sym("trunc"),
                                            sym("i32"),
                                            [sym("call-ext-raw"), "pthread_cond_broadcast", 0, [sym("+"), sym("b"), 64]]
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
                    [sym("=="), sym("b1"), 0],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("b0"), 1], [sym("=="), sym("b0"), 2]],
                        [
                            sym("progn"),
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), sym("dst")],
                                0,
                                [
                                    sym("trunc"),
                                    sym("i8"),
                                    [sym("if"), [sym("and"), [sym("=="), sym("b0"), 1], [sym(">"), sym("slen"), 106]], 106, sym("slen")]
                                ]
                            ],
                            [sym("store"), sym("i8"), [sym("i64->ptr"), sym("dst")], 1, [sym("trunc"), sym("i8"), sym("b0")]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("b0"), 10],
                            [
                                sym("progn"),
                                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("dst")], 0, [sym("trunc"), sym("i8"), sym("slen")]],
                                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("dst")], 1, [sym("trunc"), sym("i8"), 30]]
                            ]
                        ]
                    ]
                ]
            ],
            [sym("ret"), sym("dst")]
        ],
        [
            sym("routine"),
            "rt_pal_sun_path_too_long",
            [[sym("sa"), sym("i64")], [sym("slen"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("if"), [sym("or"), [sym("=="), sym("sa"), 0], [sym("<"), sym("slen"), 3]], [sym("ret"), 0]],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("sa")], 0]],
                    1
                ],
                [sym("ret"), 0]
            ],
            [
                sym("let"),
                [[sym("n"), sym("i64"), 0], [sym("lim"), sym("i64"), [sym("-"), sym("slen"), 2]]],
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
                                [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("sa"), 2]], sym("n")]
                            ],
                            0
                        ],
                        [sym("break")]
                    ],
                    [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                ],
                [sym("ret"), [sym("if"), [sym(">"), sym("n"), 103], 1, 0]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sockaddr_len_darwin",
            [[sym("sa"), sym("i64")], [sym("slen"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("sa"), 0], [sym("<"), sym("slen"), 2]],
                [sym("ret"), sym("slen")]
            ],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa")], 1]], 1],
                    [sym(">"), sym("slen"), 106]
                ],
                [sym("ret"), 106]
            ],
            [sym("ret"), sym("slen")]
        ],
        [
            sym("routine"),
            "rt_pal_sockaddr_from_darwin",
            [[sym("addr"), sym("i64")], [sym("addrlen_ptr"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("if"), [sym("=="), sym("addr"), 0], [sym("ret")]],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym("!="), sym("addrlen_ptr"), 0],
                    [
                        sym("<"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("addrlen_ptr")], 0]],
                        2
                    ]
                ],
                [sym("ret")]
            ],
            [
                sym("let"),
                [
                    [
                        sym("fam"),
                        sym("i64"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("addr")], 1]]
                    ]
                ],
                [sym("if"), [sym("=="), sym("fam"), 30], [sym("set!"), sym("fam"), 10]],
                [
                    sym("store"),
                    sym("i16"),
                    [sym("i64->ptr"), sym("addr")],
                    0,
                    [sym("trunc"), sym("i16"), sym("fam")]
                ]
            ],
            [sym("ret")]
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
                            [sym("ddom"), sym("i64"), [sym("if"), [sym("=="), sym("domain"), 10], 30, sym("domain")]],
                            [sym("base_ty"), sym("i64"), [sym("and"), sym("stype"), 255]],
                            [sym("want_nb"), sym("b1"), [sym("!="), [sym("and"), sym("stype"), 2048], 0]],
                            [sym("want_ce"), sym("b1"), [sym("!="), [sym("and"), sym("stype"), 524288], 0]],
                            [
                                sym("fd"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [
                                        sym("trunc"),
                                        sym("i32"),
                                        [sym("call-ext-raw"), "socket", 0, sym("ddom"), sym("base_ty"), sym("proto")]
                                    ]
                                ]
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
                        sym("if"),
                        [sym("!="), [sym("call"), "rt_pal_sun_path_too_long", sym("addr"), sym("addrlen")], 0],
                        [sym("ret"), -36]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]],
                            [
                                sym("p"),
                                sym("i64"),
                                [sym("call"), "rt_pal_sockaddr_to_darwin", sym("addr"), sym("addrlen"), sym("sa_i")]
                            ],
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [
                                        sym("trunc"),
                                        sym("i32"),
                                        [
                                            sym("call-ext-raw"),
                                            "bind",
                                            0,
                                            sym("fd"),
                                            sym("p"),
                                            [sym("call"), "rt_pal_sockaddr_len_darwin", sym("p"), sym("addrlen")]
                                        ]
                                    ]
                                ]
                            ]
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
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "listen", 0, sym("fd"), sym("backlog")]]
                                ]
                            ]
                        ],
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
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [
                                        sym("trunc"),
                                        sym("i32"),
                                        [sym("call-ext-raw"), "accept", 0, sym("fd"), sym("addr"), sym("addrlen_ptr")]
                                    ]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("cfd"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("call-void"), "rt_pal_sockaddr_from_darwin", sym("addr"), sym("addrlen_ptr")],
                        [sym("call-void"), "rt_pal_fcntl_cloexec", sym("cfd")],
                        [
                            sym("call-void"),
                            "rt_pal_fcntl_nonblock",
                            sym("cfd"),
                            [sym("if"), [sym("!="), [sym("and"), sym("flags"), 2048], 0], 1, 0]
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
                        sym("if"),
                        [sym("!="), [sym("call"), "rt_pal_sun_path_too_long", sym("addr"), sym("addrlen")], 0],
                        [sym("ret"), -36]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]],
                            [
                                sym("p"),
                                sym("i64"),
                                [sym("call"), "rt_pal_sockaddr_to_darwin", sym("addr"), sym("addrlen"), sym("sa_i")]
                            ],
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [
                                        sym("trunc"),
                                        sym("i32"),
                                        [
                                            sym("call-ext-raw"),
                                            "connect",
                                            0,
                                            sym("fd"),
                                            sym("p"),
                                            [sym("call"), "rt_pal_sockaddr_len_darwin", sym("p"), sym("addrlen")]
                                        ]
                                    ]
                                ]
                            ]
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
                        sym("if"),
                        [sym("!="), [sym("call"), "rt_pal_sun_path_too_long", sym("addr"), sym("addrlen")], 0],
                        [sym("ret"), -36]
                    ],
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
                            [sym("dfl0"), sym("i64"), [sym("and"), sym("flags"), -16449]],
                            [
                                sym("dfl"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("flags"), 64], 0],
                                    [sym("or"), sym("dfl0"), 128],
                                    sym("dfl0")
                                ]
                            ],
                            [
                                sym("dlen"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("!="), sym("p"), 0],
                                    [sym("call"), "rt_pal_sockaddr_len_darwin", sym("p"), sym("addrlen")],
                                    0
                                ]
                            ],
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
                                    sym("dlen")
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
            "rt_pal_sendmsg",
            [[sym("fd"), sym("i64")], [sym("mh"), sym("i64")], [sym("flags"), sym("i64")]],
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
                            [sym("dfl0"), sym("i64"), [sym("and"), sym("flags"), -16449]],
                            [
                                sym("dfl"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("flags"), 64], 0],
                                    [sym("or"), sym("dfl0"), 128],
                                    sym("dfl0")
                                ]
                            ],
                            [sym("rc"), sym("i64"), [sym("call-ext-raw"), "sendmsg", 0, sym("fd"), sym("mh"), sym("dfl")]]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), sym("rc")]
                    ]
                ],
                [sym("portable"), [sym("ret"), -38]]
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
                        sym("let*"),
                        [
                            [sym("dfl0"), sym("i64"), [sym("and"), sym("flags"), -65]],
                            [
                                sym("dfl"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("flags"), 64], 0],
                                    [sym("or"), sym("dfl0"), 128],
                                    sym("dfl0")
                                ]
                            ],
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
                                    sym("dfl"),
                                    sym("addr"),
                                    sym("addrlen_ptr")
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("call-void"), "rt_pal_sockaddr_from_darwin", sym("addr"), sym("addrlen_ptr")],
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
            "rt_pal_darwin_so_opt",
            [[sym("optname"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("if"), [sym("=="), sym("optname"), 1], [sym("ret"), 1]],
            [sym("if"), [sym("=="), sym("optname"), 2], [sym("ret"), 4]],
            [sym("if"), [sym("=="), sym("optname"), 3], [sym("ret"), 4104]],
            [sym("if"), [sym("=="), sym("optname"), 4], [sym("ret"), 4103]],
            [sym("if"), [sym("=="), sym("optname"), 5], [sym("ret"), 16]],
            [sym("if"), [sym("=="), sym("optname"), 6], [sym("ret"), 32]],
            [sym("if"), [sym("=="), sym("optname"), 7], [sym("ret"), 4097]],
            [sym("if"), [sym("=="), sym("optname"), 8], [sym("ret"), 4098]],
            [sym("if"), [sym("=="), sym("optname"), 9], [sym("ret"), 8]],
            [sym("if"), [sym("=="), sym("optname"), 10], [sym("ret"), 256]],
            [sym("if"), [sym("=="), sym("optname"), 13], [sym("ret"), 4224]],
            [sym("if"), [sym("=="), sym("optname"), 15], [sym("ret"), 512]],
            [sym("if"), [sym("=="), sym("optname"), 18], [sym("ret"), 4100]],
            [sym("if"), [sym("=="), sym("optname"), 19], [sym("ret"), 4099]],
            [sym("if"), [sym("=="), sym("optname"), 20], [sym("ret"), 4102]],
            [sym("if"), [sym("=="), sym("optname"), 21], [sym("ret"), 4101]],
            [sym("ret"), -1]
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
                            [
                                sym("dopt"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("level"), 1],
                                    [sym("call"), "rt_pal_darwin_so_opt", sym("optname")],
                                    sym("optname")
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("dopt"), 0], [sym("ret"), -92]],
                        [
                            sym("if"),
                            [sym("and"), [sym("=="), sym("level"), 41], [sym("=="), sym("optname"), 26]],
                            [sym("set!"), sym("dopt"), 27]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("rc"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [
                                            sym("trunc"),
                                            sym("i32"),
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
                            [
                                sym("dopt"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("level"), 1],
                                    [sym("call"), "rt_pal_darwin_so_opt", sym("optname")],
                                    sym("optname")
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("dopt"), 0], [sym("ret"), -92]],
                        [
                            sym("if"),
                            [sym("and"), [sym("=="), sym("level"), 41], [sym("=="), sym("optname"), 26]],
                            [sym("set!"), sym("dopt"), 27]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("rc"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [
                                            sym("trunc"),
                                            sym("i32"),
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
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [
                                        sym("trunc"),
                                        sym("i32"),
                                        [sym("call-ext-raw"), "getsockname", 0, sym("fd"), sym("addr"), sym("addrlen_ptr")]
                                    ]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("call-void"), "rt_pal_sockaddr_from_darwin", sym("addr"), sym("addrlen_ptr")],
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
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [
                                        sym("trunc"),
                                        sym("i32"),
                                        [sym("call-ext-raw"), "getsockname", 0, sym("fd"), sym("addr"), sym("addrlen_ptr")]
                                    ]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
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
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "shutdown", 0, sym("fd"), sym("how")]]
                                ]
                            ]
                        ],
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
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [
                                        sym("trunc"),
                                        sym("i32"),
                                        [sym("call-ext-raw"), "poll", 0, sym("fds"), sym("nfds"), sym("timeout_ms")]
                                    ]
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
                        [[sym("dfl"), sym("i64"), [sym("if"), [sym("!="), [sym("and"), sym("flags"), 1], 0], 1, 2]]],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("flags"), 16], 0],
                            [sym("set!"), sym("dfl"), [sym("or"), sym("dfl"), 16]]
                        ],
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
                            [sym("!="), [sym("and"), sym("lfl"), 128], 0],
                            [sym("set!"), sym("pfl"), [sym("or"), sym("pfl"), 512]]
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
                            [sym("!="), [sym("and"), sym("lfl"), 32768], 0],
                            [sym("set!"), sym("pfl"), [sym("or"), sym("pfl"), 128]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("lfl"), 16384], 0],
                            [sym("set!"), sym("pfl"), [sym("or"), sym("pfl"), 256]]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("dfd"), sym("i64"), [sym("if"), [sym("=="), sym("dirfd"), -100], -2, sym("dirfd")]],
                                [sym("os_fl"), sym("i64"), [sym("call"), "rt_pal_map_open_flags", sym("pfl")]],
                                [
                                    sym("fd"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [
                                            sym("trunc"),
                                            sym("i32"),
                                            [sym("call-ext-raw"), "openat", 3, sym("dfd"), sym("path"), sym("os_fl"), sym("mode")]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("<"), sym("fd"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                            [sym("ret"), sym("fd")]
                        ]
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
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "clock_gettime", 0, sym("dclk"), sym("ts_i")]]
                                ]
                            ]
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
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "nanosleep", 0, sym("req"), sym("rem")]]
                                ]
                            ]
                        ],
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
                    [sym("or"), [sym("=="), sym("cmd"), 0], [sym("=="), sym("cmd"), 9]],
                    [
                        sym("if"),
                        [sym("=="), sym("ts_i"), 0],
                        [sym("tailcall"), "rt_pal_futex_wait", sym("addr"), sym("val"), -1],
                        [
                            sym("let*"),
                            [
                                [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]],
                                [sym("sec"), sym("i64"), [sym("load"), sym("i64"), sym("tp"), 0]],
                                [sym("nsec"), sym("i64"), [sym("load"), sym("i64"), sym("tp"), 8]]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("<"), sym("sec"), 0],
                                    [sym("<"), sym("nsec"), 0],
                                    [sym(">="), sym("nsec"), 1000000000]
                                ],
                                [sym("ret"), -22]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("ns"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [
                                                sym("or"),
                                                [sym(">"), sym("sec"), 9223372036],
                                                [sym("and"), [sym("=="), sym("sec"), 9223372036], [sym(">"), sym("nsec"), 854775807]]
                                            ],
                                            9223372036854775807,
                                            [sym("+"), [sym("*"), sym("sec"), 1000000000], sym("nsec")]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("cmd"), 9],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("now_ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                                            [
                                                sym("crc"),
                                                sym("i64"),
                                                [
                                                    sym("call"),
                                                    "rt_pal_sys_clock_gettime",
                                                    [sym("if"), [sym("!="), [sym("and"), sym("op"), 256], 0], 0, 1],
                                                    sym("now_ts")
                                                ]
                                            ]
                                        ],
                                        [sym("if"), [sym("<"), sym("crc"), 0], [sym("ret"), sym("crc")]],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("now"),
                                                    sym("i64"),
                                                    [
                                                        sym("+"),
                                                        [sym("*"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("now_ts")], 0], 1000000000],
                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("now_ts")], 8]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("set!"),
                                                sym("ns"),
                                                [sym("if"), [sym(">"), sym("ns"), sym("now")], [sym("-"), sym("ns"), sym("now")], 0]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("tailcall"), "rt_pal_futex_wait", sym("addr"), sym("val"), sym("ns")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("cmd"), 1], [sym("=="), sym("cmd"), 10]],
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
                    [
                        sym("let"),
                        [
                            [
                                sym("dcmd"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("cmd"), 1030],
                                    67,
                                    [sym("if"), [sym("or"), [sym("=="), sym("cmd"), 0], [sym("=="), sym("cmd"), 1]], sym("cmd"), -1]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("dcmd"), 0],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("rc"),
                                        sym("i64"),
                                        [
                                            sym("sext"),
                                            sym("i64"),
                                            [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "fcntl", 2, sym("fd"), sym("dcmd"), sym("arg")]]
                                        ]
                                    ]
                                ],
                                [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                                [sym("ret"), sym("rc")]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("cmd"), 2],
                        [
                            sym("let"),
                            [
                                [
                                    sym("rc"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [
                                            sym("trunc"),
                                            sym("i32"),
                                            [sym("call-ext-raw"), "fcntl", 2, sym("fd"), 2, [sym("and"), sym("arg"), 1]]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                            [sym("ret"), 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("cmd"), 3], [sym("=="), sym("cmd"), 4]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("fl"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "fcntl", 2, sym("fd"), 3]]
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("<"), sym("fl"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                            [
                                sym("if"),
                                [sym("=="), sym("cmd"), 3],
                                [
                                    sym("ret"),
                                    [
                                        sym("or"),
                                        [sym("and"), sym("fl"), 3],
                                        [
                                            sym("or"),
                                            [sym("if"), [sym("!="), [sym("and"), sym("fl"), 4], 0], 2048, 0],
                                            [sym("if"), [sym("!="), [sym("and"), sym("fl"), 8], 0], 1024, 0]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("nfl"),
                                        sym("i64"),
                                        [
                                            sym("or"),
                                            [sym("and"), sym("fl"), -13],
                                            [
                                                sym("or"),
                                                [sym("if"), [sym("!="), [sym("and"), sym("arg"), 2048], 0], 4, 0],
                                                [sym("if"), [sym("!="), [sym("and"), sym("arg"), 1024], 0], 8, 0]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("rc"),
                                        sym("i64"),
                                        [
                                            sym("sext"),
                                            sym("i64"),
                                            [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "fcntl", 2, sym("fd"), 4, sym("nfl")]]
                                        ]
                                    ]
                                ],
                                [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                                [sym("ret"), 0]
                            ]
                        ]
                    ],
                    [sym("ret"), -22]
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
                                [sym("sext"), sym("i64"), [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pipe", 0, sym("fds")]]]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("rfd"),
                                    sym("i64"),
                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("fds")], 0]]
                                ],
                                [
                                    sym("wfd"),
                                    sym("i64"),
                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("fds")], 4]]
                                ],
                                [sym("err"), sym("i64"), 0]
                            ],
                            [
                                sym("if"),
                                [sym("!="), [sym("and"), sym("flags"), 524288], 0],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("err"), [sym("call"), "rt_pal_fcntl_cloexec", sym("rfd")]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("err"), 0],
                                        [sym("set!"), sym("err"), [sym("call"), "rt_pal_fcntl_cloexec", sym("wfd")]]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("=="), sym("err"), 0], [sym("!="), [sym("and"), sym("flags"), 2048], 0]],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("err"), [sym("call"), "rt_pal_fcntl_nonblock", sym("rfd"), 1]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("err"), 0],
                                        [sym("set!"), sym("err"), [sym("call"), "rt_pal_fcntl_nonblock", sym("wfd"), 1]]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("err"), 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_pal_close", sym("rfd")],
                                    [sym("call-void"), "rt_pal_close", sym("wfd")],
                                    [sym("ret"), sym("err")]
                                ]
                            ],
                            [sym("ret"), 0]
                        ]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("pipe2"), sym("fds"), sym("flags")]]]
            ]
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
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let*"),
                        [
                            [sym("dfd"), sym("i64"), [sym("if"), [sym("=="), sym("dirfd"), -100], -2, sym("dirfd")]],
                            [sym("dfl"), sym("i64"), [sym("if"), [sym("!="), [sym("and"), sym("flags"), 512], 0], 128, 0]],
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [
                                        sym("trunc"),
                                        sym("i32"),
                                        [sym("call-ext-raw"), "unlinkat", 0, sym("dfd"), sym("path"), sym("dfl")]
                                    ]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [
                    sym("portable"),
                    [sym("ret"), [sym("sys"), sym("unlinkat"), sym("dirfd"), sym("path"), sym("flags")]]
                ]
            ]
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
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "fchmod", 0, sym("fd"), sym("mode")]]
                                ]
                            ]
                        ],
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
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [
                                        sym("trunc"),
                                        sym("i32"),
                                        [sym("call-ext-raw"), "waitpid", 0, sym("pid"), sym("st_ptr"), sym("opts")]
                                    ]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [
                            sym("if"),
                            [sym("and"), [sym(">"), sym("rc"), 0], [sym("!="), sym("st_ptr"), 0]],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("ws"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("st_ptr")], 0]]
                                    ],
                                    [sym("lo"), sym("i64"), [sym("and"), sym("ws"), 127]]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("lo"), 127],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("ls"),
                                                sym("i64"),
                                                [sym("call"), "rt_pal_unmap_sig", [sym("and"), [sym("shr"), sym("ws"), 8], 255]]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym(">"), sym("ls"), 0],
                                            [
                                                sym("store"),
                                                sym("i32"),
                                                [sym("i64->ptr"), sym("st_ptr")],
                                                0,
                                                [sym("trunc"), sym("i32"), [sym("or"), [sym("and"), sym("ws"), -65281], [sym("shl"), sym("ls"), 8]]]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("lo"), 0],
                                        [
                                            sym("let"),
                                            [[sym("ls"), sym("i64"), [sym("call"), "rt_pal_unmap_sig", sym("lo")]]],
                                            [
                                                sym("if"),
                                                [sym(">"), sym("ls"), 0],
                                                [
                                                    sym("store"),
                                                    sym("i32"),
                                                    [sym("i64->ptr"), sym("st_ptr")],
                                                    0,
                                                    [sym("trunc"), sym("i32"), [sym("or"), [sym("and"), sym("ws"), -128], sym("ls")]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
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
            "rt_pal_waitid_exited_nowait",
            [[sym("pid"), sym("i64")], [sym("si"), sym("i64")]],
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
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "waitid", 0, 1, sym("pid"), sym("si"), 36]]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), -38]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_waitid_exited_nowait_nohang",
            [[sym("pid"), sym("i64")], [sym("si"), sym("i64")]],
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
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "waitid", 0, 1, sym("pid"), sym("si"), 37]]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), -38]]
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
                        [
                            [
                                sym("dsig"),
                                sym("i64"),
                                [sym("if"), [sym("=="), sym("sig"), 0], 0, [sym("call"), "rt_pal_map_sig", sym("sig")]]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("dsig"), 0], [sym("ret"), -22]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("rc"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "kill", 0, sym("pid"), sym("dsig")]]
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                            [sym("ret"), 0]
                        ]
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
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "dup2", 0, sym("oldfd"), sym("newfd")]]
                                ]
                            ]
                        ],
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
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "ioctl", 2, sym("fd"), sym("req"), sym("arg")]]
                                ]
                            ]
                        ],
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
            "rt_pal_sys_enosys1",
            [[sym("a0"), sym("i64")]],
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
            "rt_pal_map_rlimit_res",
            [[sym("res"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("res"), 0], [sym("ret"), 0]],
            [sym("if"), [sym("=="), sym("res"), 1], [sym("ret"), 1]],
            [sym("if"), [sym("=="), sym("res"), 2], [sym("ret"), 2]],
            [sym("if"), [sym("=="), sym("res"), 3], [sym("ret"), 3]],
            [sym("if"), [sym("=="), sym("res"), 4], [sym("ret"), 4]],
            [sym("if"), [sym("=="), sym("res"), 5], [sym("ret"), 5]],
            [sym("if"), [sym("=="), sym("res"), 6], [sym("ret"), 7]],
            [sym("if"), [sym("=="), sym("res"), 7], [sym("ret"), 8]],
            [sym("if"), [sym("=="), sym("res"), 8], [sym("ret"), 6]],
            [sym("if"), [sym("=="), sym("res"), 9], [sym("ret"), 5]],
            [sym("ret"), -1]
        ],
        [
            sym("routine"),
            "rt_pal_map_sig",
            [[sym("sig"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("or"), [sym("<"), sym("sig"), 1], [sym(">"), sym("sig"), 31]], [sym("ret"), -1]],
            [sym("if"), [sym("=="), sym("sig"), 7], [sym("ret"), 10]],
            [sym("if"), [sym("=="), sym("sig"), 10], [sym("ret"), 30]],
            [sym("if"), [sym("=="), sym("sig"), 12], [sym("ret"), 31]],
            [sym("if"), [sym("=="), sym("sig"), 16], [sym("ret"), -1]],
            [sym("if"), [sym("=="), sym("sig"), 17], [sym("ret"), 20]],
            [sym("if"), [sym("=="), sym("sig"), 18], [sym("ret"), 19]],
            [sym("if"), [sym("=="), sym("sig"), 19], [sym("ret"), 17]],
            [sym("if"), [sym("=="), sym("sig"), 20], [sym("ret"), 18]],
            [sym("if"), [sym("=="), sym("sig"), 23], [sym("ret"), 16]],
            [sym("if"), [sym("=="), sym("sig"), 29], [sym("ret"), 23]],
            [sym("if"), [sym("=="), sym("sig"), 30], [sym("ret"), -1]],
            [sym("if"), [sym("=="), sym("sig"), 31], [sym("ret"), 12]],
            [sym("ret"), sym("sig")]
        ],
        [
            sym("routine"),
            "rt_pal_unmap_sig",
            [[sym("dsig"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("or"), [sym("<"), sym("dsig"), 1], [sym(">"), sym("dsig"), 31]], [sym("ret"), -1]],
            [sym("if"), [sym("=="), sym("dsig"), 7], [sym("ret"), -1]],
            [sym("if"), [sym("=="), sym("dsig"), 10], [sym("ret"), 7]],
            [sym("if"), [sym("=="), sym("dsig"), 12], [sym("ret"), 31]],
            [sym("if"), [sym("=="), sym("dsig"), 16], [sym("ret"), 23]],
            [sym("if"), [sym("=="), sym("dsig"), 17], [sym("ret"), 19]],
            [sym("if"), [sym("=="), sym("dsig"), 18], [sym("ret"), 20]],
            [sym("if"), [sym("=="), sym("dsig"), 19], [sym("ret"), 18]],
            [sym("if"), [sym("=="), sym("dsig"), 20], [sym("ret"), 17]],
            [sym("if"), [sym("=="), sym("dsig"), 23], [sym("ret"), 29]],
            [sym("if"), [sym("=="), sym("dsig"), 29], [sym("ret"), -1]],
            [sym("if"), [sym("=="), sym("dsig"), 30], [sym("ret"), 10]],
            [sym("if"), [sym("=="), sym("dsig"), 31], [sym("ret"), 12]],
            [sym("ret"), sym("dsig")]
        ],
        [
            sym("routine"),
            "rt_pal_xlate_sigmask",
            [[sym("m"), sym("i64")], [sym("dir"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("out"), sym("i64"), 0], [sym("n"), sym("i64"), 1]],
                [
                    sym("while"),
                    [sym("<="), sym("n"), 31],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("m"), [sym("shl"), 1, [sym("-"), sym("n"), 1]]], 0],
                        [
                            sym("let"),
                            [
                                [
                                    sym("t2"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("dir"), 0],
                                        [sym("call"), "rt_pal_map_sig", sym("n")],
                                        [sym("call"), "rt_pal_unmap_sig", sym("n")]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym(">"), sym("t2"), 0],
                                [sym("set!"), sym("out"), [sym("or"), sym("out"), [sym("shl"), 1, [sym("-"), sym("t2"), 1]]]]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                ],
                [sym("ret"), sym("out")]
            ]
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
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("dsig"), sym("i64"), [sym("call"), "rt_pal_map_sig", sym("sig")]]],
                        [sym("if"), [sym("<"), sym("dsig"), 0], [sym("ret"), -22]],
                        [
                            sym("let"),
                            [
                                [sym("dact_i"), sym("i64"), 0],
                                [sym("dold_i"), sym("i64"), 0],
                                [sym("dact_buf"), sym("ptr"), [sym("alloca"), 16]],
                                [sym("dold_buf"), sym("ptr"), [sym("alloca"), 16]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("act"), 0],
                                [
                                    sym("let*"),
                                    [
                                        [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]],
                                        [sym("h"), sym("i64"), [sym("load"), sym("i64"), sym("ap"), 0]],
                                        [sym("lf"), sym("i64"), [sym("load"), sym("i64"), sym("ap"), 8]],
                                        [sym("lm"), sym("i64"), [sym("load"), sym("i64"), sym("ap"), 24]],
                                        [sym("df"), sym("i64"), 0]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("and"), sym("lf"), 1], 0],
                                        [sym("set!"), sym("df"), [sym("or"), sym("df"), 8]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("and"), sym("lf"), 2], 0],
                                        [sym("set!"), sym("df"), [sym("or"), sym("df"), 32]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("and"), sym("lf"), 4], 0],
                                        [sym("set!"), sym("df"), [sym("or"), sym("df"), 64]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("and"), sym("lf"), 134217728], 0],
                                        [sym("set!"), sym("df"), [sym("or"), sym("df"), 1]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("and"), sym("lf"), 268435456], 0],
                                        [sym("set!"), sym("df"), [sym("or"), sym("df"), 2]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("and"), sym("lf"), 2147483648], 0],
                                        [sym("set!"), sym("df"), [sym("or"), sym("df"), 4]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("and"), sym("lf"), 1073741824], 0],
                                        [sym("set!"), sym("df"), [sym("or"), sym("df"), 16]]
                                    ],
                                    [sym("store"), sym("i64"), sym("dact_buf"), 0, sym("h")],
                                    [
                                        sym("store"),
                                        sym("i32"),
                                        sym("dact_buf"),
                                        8,
                                        [sym("trunc"), sym("i32"), [sym("call"), "rt_pal_xlate_sigmask", sym("lm"), 0]]
                                    ],
                                    [sym("store"), sym("i32"), sym("dact_buf"), 12, [sym("trunc"), sym("i32"), sym("df")]],
                                    [sym("set!"), sym("dact_i"), [sym("ptr->i64"), sym("dact_buf")]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("oldact"), 0],
                                [
                                    sym("progn"),
                                    [sym("memset"), sym("dold_buf"), [sym("trunc"), sym("i8"), 0], 16],
                                    [sym("set!"), sym("dold_i"), [sym("ptr->i64"), sym("dold_buf")]]
                                ]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("rc"),
                                        sym("i64"),
                                        [
                                            sym("sext"),
                                            sym("i64"),
                                            [
                                                sym("trunc"),
                                                sym("i32"),
                                                [sym("call-ext-raw"), "sigaction", 0, sym("dsig"), sym("dact_i"), sym("dold_i")]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                                [
                                    sym("if"),
                                    [sym("!="), sym("oldact"), 0],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("oldact")]],
                                            [sym("df"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("dold_buf"), 12]]],
                                            [sym("lf"), sym("i64"), 0]
                                        ],
                                        [sym("memset"), sym("op"), [sym("trunc"), sym("i8"), 0], 32],
                                        [sym("store"), sym("i64"), sym("op"), 0, [sym("load"), sym("i64"), sym("dold_buf"), 0]],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("and"), sym("df"), 8], 0],
                                            [sym("set!"), sym("lf"), [sym("or"), sym("lf"), 1]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("and"), sym("df"), 32], 0],
                                            [sym("set!"), sym("lf"), [sym("or"), sym("lf"), 2]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("and"), sym("df"), 64], 0],
                                            [sym("set!"), sym("lf"), [sym("or"), sym("lf"), 4]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("and"), sym("df"), 1], 0],
                                            [sym("set!"), sym("lf"), [sym("or"), sym("lf"), 134217728]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("and"), sym("df"), 2], 0],
                                            [sym("set!"), sym("lf"), [sym("or"), sym("lf"), 268435456]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("and"), sym("df"), 4], 0],
                                            [sym("set!"), sym("lf"), [sym("or"), sym("lf"), 2147483648]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("and"), sym("df"), 16], 0],
                                            [sym("set!"), sym("lf"), [sym("or"), sym("lf"), 1073741824]]
                                        ],
                                        [sym("store"), sym("i64"), sym("op"), 8, sym("lf")],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            sym("op"),
                                            24,
                                            [
                                                sym("call"),
                                                "rt_pal_xlate_sigmask",
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("dold_buf"), 8]],
                                                1
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("ret"), 0]
                            ]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("ret"),
                        [sym("sys"), sym("rt_sigaction"), sym("sig"), sym("act"), sym("oldact"), sym("sigsetsize")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sys_getrlimit",
            [[sym("res"), sym("i64")], [sym("rlim"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("dres"), sym("i64"), [sym("call"), "rt_pal_map_rlimit_res", sym("res")]]],
                        [sym("if"), [sym("<"), sym("dres"), 0], [sym("ret"), -22]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("rc"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "getrlimit", 0, sym("dres"), sym("rlim")]]
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                            [
                                sym("let*"),
                                [
                                    [sym("rp"), sym("ptr"), [sym("i64->ptr"), sym("rlim")]],
                                    [sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("rp"), 0]],
                                    [sym("mx"), sym("i64"), [sym("load"), sym("i64"), sym("rp"), 8]]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("cur"), 9223372036854775807],
                                    [sym("store"), sym("i64"), sym("rp"), 0, -1]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("mx"), 9223372036854775807],
                                    [sym("store"), sym("i64"), sym("rp"), 8, -1]
                                ]
                            ],
                            [sym("ret"), 0]
                        ]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("getrlimit"), sym("res"), sym("rlim")]]]
            ]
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
            [
                sym("impl"),
                [
                    sym("apple"),
                    [sym("if"), [sym("!="), sym("pid"), 0], [sym("ret"), -38]],
                    [
                        sym("let"),
                        [[sym("dres"), sym("i64"), [sym("call"), "rt_pal_map_rlimit_res", sym("res")]]],
                        [sym("if"), [sym("<"), sym("dres"), 0], [sym("ret"), -22]],
                        [
                            sym("if"),
                            [sym("!="), sym("oldlim"), 0],
                            [
                                sym("let"),
                                [[sym("rc1"), sym("i64"), [sym("call"), "rt_pal_sys_getrlimit", sym("res"), sym("oldlim")]]],
                                [sym("if"), [sym("<"), sym("rc1"), 0], [sym("ret"), sym("rc1")]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("newlim"), 0],
                            [
                                sym("let*"),
                                [
                                    [sym("np"), sym("ptr"), [sym("i64->ptr"), sym("newlim")]],
                                    [sym("dnew"), sym("ptr"), [sym("alloca"), 16]],
                                    [sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("np"), 0]],
                                    [sym("mx"), sym("i64"), [sym("load"), sym("i64"), sym("np"), 8]]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    sym("dnew"),
                                    0,
                                    [sym("if"), [sym("=="), sym("cur"), -1], 9223372036854775807, sym("cur")]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    sym("dnew"),
                                    8,
                                    [sym("if"), [sym("=="), sym("mx"), -1], 9223372036854775807, sym("mx")]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("rc2"),
                                            sym("i64"),
                                            [
                                                sym("sext"),
                                                sym("i64"),
                                                [
                                                    sym("trunc"),
                                                    sym("i32"),
                                                    [sym("call-ext-raw"), "setrlimit", 0, sym("dres"), [sym("ptr->i64"), sym("dnew")]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("if"), [sym("<"), sym("rc2"), 0], [sym("tailcall"), "rt_pal_neg_errno"]]
                                ]
                            ]
                        ],
                        [sym("ret"), 0]
                    ]
                ],
                [
                    sym("portable"),
                    [sym("ret"), [sym("sys"), sym("prlimit64"), sym("pid"), sym("res"), sym("newlim"), sym("oldlim")]]
                ]
            ]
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
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let*"),
                        [
                            [sym("ddirfd"), sym("i64"), [sym("if"), [sym("=="), sym("dirfd"), -100], -2, sym("dirfd")]],
                            [sym("dflags"), sym("i64"), [sym("if"), [sym("!="), [sym("and"), sym("flags"), 256], 0], 32, 0]],
                            [sym("sb"), sym("ptr"), [sym("alloca"), 160]],
                            [sym("sb_i"), sym("i64"), [sym("ptr->i64"), sym("sb")]],
                            [
                                sym("use_fstat"),
                                sym("b1"),
                                [
                                    sym("and"),
                                    [sym("!="), [sym("and"), sym("flags"), 4096], 0],
                                    [
                                        sym("or"),
                                        [sym("=="), sym("path"), 0],
                                        [
                                            sym("=="),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("path")], 0]],
                                            0
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    sym("use_fstat"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "fstat", 0, sym("ddirfd"), sym("sb_i")]]
                                    ],
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [
                                            sym("trunc"),
                                            sym("i32"),
                                            [sym("call-ext-raw"), "fstatat", 0, sym("ddirfd"), sym("path"), sym("sb_i"), sym("dflags")]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [
                            sym("let"),
                            [[sym("out"), sym("ptr"), [sym("i64->ptr"), sym("out_buf")]]],
                            [sym("memset"), sym("out"), [sym("trunc"), sym("i8"), 0], 128],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("out"),
                                0,
                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("sb"), 0]]
                            ],
                            [sym("store"), sym("i64"), sym("out"), 8, [sym("load"), sym("i64"), sym("sb"), 8]],
                            [
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                16,
                                [sym("zext"), sym("i32"), [sym("load"), sym("i16"), sym("sb"), 4]]
                            ],
                            [
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                20,
                                [sym("zext"), sym("i32"), [sym("load"), sym("i16"), sym("sb"), 6]]
                            ],
                            [sym("store"), sym("i32"), sym("out"), 24, [sym("load"), sym("i32"), sym("sb"), 16]],
                            [sym("store"), sym("i32"), sym("out"), 28, [sym("load"), sym("i32"), sym("sb"), 20]],
                            [sym("store"), sym("i64"), sym("out"), 48, [sym("load"), sym("i64"), sym("sb"), 96]],
                            [sym("store"), sym("i64"), sym("out"), 72, [sym("load"), sym("i64"), sym("sb"), 32]],
                            [sym("store"), sym("i64"), sym("out"), 80, [sym("load"), sym("i64"), sym("sb"), 40]],
                            [sym("store"), sym("i64"), sym("out"), 88, [sym("load"), sym("i64"), sym("sb"), 48]],
                            [sym("store"), sym("i64"), sym("out"), 96, [sym("load"), sym("i64"), sym("sb"), 56]],
                            [sym("store"), sym("i64"), sym("out"), 104, [sym("load"), sym("i64"), sym("sb"), 64]],
                            [sym("store"), sym("i64"), sym("out"), 112, [sym("load"), sym("i64"), sym("sb"), 72]],
                            [sym("ret"), 0]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("ret"),
                        [sym("sys"), sym("newfstatat"), sym("dirfd"), sym("path"), sym("out_buf"), sym("flags")]
                    ]
                ]
            ]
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
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let*"),
                        [
                            [sym("ddirfd"), sym("i64"), [sym("if"), [sym("=="), sym("dirfd"), -100], -2, sym("dirfd")]],
                            [sym("dflags"), sym("i64"), [sym("if"), [sym("!="), [sym("and"), sym("flags"), 256], 0], 32, 0]],
                            [sym("sb"), sym("ptr"), [sym("alloca"), 160]],
                            [sym("sb_i"), sym("i64"), [sym("ptr->i64"), sym("sb")]],
                            [
                                sym("use_fstat"),
                                sym("b1"),
                                [
                                    sym("and"),
                                    [sym("!="), [sym("and"), sym("flags"), 4096], 0],
                                    [
                                        sym("or"),
                                        [sym("=="), sym("path"), 0],
                                        [
                                            sym("=="),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("path")], 0]],
                                            0
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    sym("use_fstat"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "fstat", 0, sym("ddirfd"), sym("sb_i")]]
                                    ],
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [
                                            sym("trunc"),
                                            sym("i32"),
                                            [sym("call-ext-raw"), "fstatat", 0, sym("ddirfd"), sym("path"), sym("sb_i"), sym("dflags")]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [
                            sym("let*"),
                            [
                                [sym("out"), sym("ptr"), [sym("i64->ptr"), sym("out_buf")]],
                                [sym("sdev"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("sb"), 0]]]
                            ],
                            [sym("memset"), sym("out"), [sym("trunc"), sym("i8"), 0], 256],
                            [sym("store"), sym("i32"), sym("out"), 0, [sym("trunc"), sym("i32"), 2047]],
                            [
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                16,
                                [sym("zext"), sym("i32"), [sym("load"), sym("i16"), sym("sb"), 6]]
                            ],
                            [sym("store"), sym("i32"), sym("out"), 20, [sym("load"), sym("i32"), sym("sb"), 16]],
                            [sym("store"), sym("i32"), sym("out"), 24, [sym("load"), sym("i32"), sym("sb"), 20]],
                            [sym("store"), sym("i16"), sym("out"), 28, [sym("load"), sym("i16"), sym("sb"), 4]],
                            [sym("store"), sym("i64"), sym("out"), 32, [sym("load"), sym("i64"), sym("sb"), 8]],
                            [sym("store"), sym("i64"), sym("out"), 40, [sym("load"), sym("i64"), sym("sb"), 96]],
                            [sym("store"), sym("i64"), sym("out"), 64, [sym("load"), sym("i64"), sym("sb"), 32]],
                            [
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                72,
                                [sym("trunc"), sym("i32"), [sym("load"), sym("i64"), sym("sb"), 40]]
                            ],
                            [sym("store"), sym("i64"), sym("out"), 80, [sym("load"), sym("i64"), sym("sb"), 80]],
                            [
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                88,
                                [sym("trunc"), sym("i32"), [sym("load"), sym("i64"), sym("sb"), 88]]
                            ],
                            [sym("store"), sym("i64"), sym("out"), 96, [sym("load"), sym("i64"), sym("sb"), 64]],
                            [
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                104,
                                [sym("trunc"), sym("i32"), [sym("load"), sym("i64"), sym("sb"), 72]]
                            ],
                            [sym("store"), sym("i64"), sym("out"), 112, [sym("load"), sym("i64"), sym("sb"), 48]],
                            [
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                120,
                                [sym("trunc"), sym("i32"), [sym("load"), sym("i64"), sym("sb"), 56]]
                            ],
                            [
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                136,
                                [sym("trunc"), sym("i32"), [sym("and"), [sym("shr"), sym("sdev"), 24], 255]]
                            ],
                            [
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                140,
                                [sym("trunc"), sym("i32"), [sym("and"), sym("sdev"), 16777215]]
                            ],
                            [sym("ret"), 0]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("ret"),
                        [sym("sys"), sym("statx"), sym("dirfd"), sym("path"), sym("flags"), sym("mask"), sym("out_buf")]
                    ]
                ]
            ]
        ]
    ]

# Return FFI value marshaling, cleanup unwind, error buffer, and foreign-memory builtins (§3.2). Every builtin that
# reads, writes, copies, allocates or frees foreign memory (and the raw-pointer sys-fd-*-ptr ones) starts with the
# Tier-1 gate (sandbox == 2 tail-calls rt_ffi_sb_cap_val): a host closure handed to a sandbox reaches these entries
# past every static check. So do the c-str marshalers (rt_ffi_val_to_cstr_buf, rt_ffi_cstr_to_val), behind the gate
# air-lower emits ahead of every extern-c call and ffi-callback address. ffi-ptr-add, ffi-null-ptr, ffi-ptr-null?
# and the scalar marshalers only compute, compare or convert integers and floats.
def xa_air_rt_pal_ffi_routines():
    return [
        [
            sym("routine"),
            "rt_ffi_sb_cap_val",
            None,
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_sb_cap_err"],
            [sym("ret"), [None]]
        ],
        [
            sym("routine"),
            "rt_ffi_sb_cap_i64",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_sb_cap_err"],
            [sym("ret"), 0]
        ],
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
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("tailcall"), "rt_ffi_sb_cap_val"]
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
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("tailcall"), "rt_ffi_sb_cap_i64"]
            ],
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
                        [sym("u<="), [sym("+"), sym("i"), 8], sym("slen")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("x"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("src"), sym("i")]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("!="),
                                    [
                                        sym("and"),
                                        [sym("and"), [sym("-"), sym("x"), 72340172838076673], [sym("xor"), sym("x"), -1]],
                                        -9187201950435737472
                                    ],
                                    0
                                ],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_cstr_nul"]],
                                    [sym("ret"), 0]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]]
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
                        sym("if"),
                        [sym("u<"), sym("slen"), 1024],
                        [
                            sym("let*"),
                            [
                                [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                [
                                    sym("top"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70080]], 0]
                                ],
                                [sym("need"), sym("i64"), [sym("and"), [sym("+"), sym("slen"), 32], -16]]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym(">="), sym("top"), 0], [sym("u<="), [sym("+"), sym("top"), sym("need")], 2048]],
                                [
                                    sym("let"),
                                    [[sym("node"), sym("i64"), [sym("+"), [sym("+"), sym("tc"), 70144], sym("top")]]],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("node")],
                                        0,
                                        [sym("tc-load"), sym("ffi-cleanup-top")]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("node")], 8, 0],
                                    [sym("tc-store"), sym("ffi-cleanup-top"), sym("node")],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("tc"), 70080]],
                                        0,
                                        [sym("+"), sym("top"), sym("need")]
                                    ],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("slen"), 0],
                                        [
                                            sym("memcpy"),
                                            [sym("i64->ptr"), [sym("+"), sym("node"), 16]],
                                            [sym("i64->ptr"), sym("src")],
                                            sym("slen")
                                        ]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i8"),
                                        [sym("i64->ptr"), [sym("+"), [sym("+"), sym("node"), 16], sym("slen")]],
                                        0,
                                        [sym("trunc"), sym("i8"), 0]
                                    ],
                                    [sym("ret"), [sym("+"), sym("node"), 16]]
                                ]
                            ]
                        ]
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
            "rt_ffi_cleanup_free_node",
            [[sym("node"), sym("i64")], [sym("sz"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), sym("sz"), 0],
                [
                    sym("let"),
                    [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 70080]],
                        0,
                        [sym("-"), sym("node"), [sym("+"), sym("tc"), 70144]]
                    ],
                    [sym("ret")]
                ]
            ],
            [sym("call-void"), "rt_pal_munmap_raw", sym("node"), sym("sz")]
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
                        [sym("call-void"), "rt_ffi_cleanup_free_node", sym("cur"), sym("sz")]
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
                        [sym("call-void"), "rt_ffi_cleanup_free_node", sym("cur"), sym("sz")],
                        [sym("set!"), sym("cur"), sym("prev")]
                    ]
                ],
                [sym("tc-store"), sym("ffi-cleanup-top"), sym("target_top")]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_err_active_add",
            [[sym("delta"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("portable"),
                    [
                        sym("xadd"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_err_active"]],
                        0,
                        sym("delta")
                    ],
                    [sym("ret")]
                ]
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
                            [sym("if"), [sym(">"), sym("msg_len"), 1023], 1023, sym("msg_len")]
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
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("ffi-last-err")], 0],
                    [
                        sym("progn"),
                        [sym("tc-store"), sym("ffi-last-err"), 1],
                        [sym("call-void"), "rt_lib_err_active_add", 1]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_clear_last_err",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), [sym("tc-load"), sym("ffi-last-err")], 0],
                [
                    sym("progn"),
                    [sym("tc-store"), sym("ffi-last-err"), 0],
                    [sym("call-void"), "rt_lib_err_active_add", -1]
                ]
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
                sym("let"),
                [
                    [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
                    [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("and"), [sym("or"), sym("wp"), sym("wo")], 7], 0],
                        [sym(">"), sym("wp"), 0]
                    ],
                    [
                        sym("let"),
                        [[sym("sum"), sym("i64"), [sym("+"), sym("wp"), sym("wo")]]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym(">="), sym("sum"), 0],
                                [
                                    sym("if"),
                                    [sym(">="), sym("wo"), 0],
                                    [sym(">="), sym("sum"), sym("wp")],
                                    [sym("<="), sym("sum"), sym("wp")]
                                ]
                            ],
                            [sym("ret"), [sym("i64->val"), sym("sum")]]
                        ]
                    ]
                ]
            ],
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
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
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
                [sym("if"), [sym(">"), sym("n"), 0], [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")]],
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
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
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
                    sym("let*"),
                    [
                        [sym("w"), sym("i64"), [sym("val->i64"), sym("b")]],
                        [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("tg"), 5],
                        [
                            sym("let*"),
                            [
                                [sym("obj"), sym("i64"), [sym("-"), sym("w"), 5]],
                                [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), [sym("and"), sym("hdr"), 248], 248],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_not_u8v_or_str"]],
                                    [sym("ret"), [None]]
                                ]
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
                                        sym("progn"),
                                        [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")],
                                        [
                                            sym("memcpy"),
                                            [sym("i64->ptr"), sym("p")],
                                            [sym("i64->ptr"), [sym("+"), sym("obj"), 16]],
                                            sym("n")
                                        ]
                                    ]
                                ],
                                [sym("tailcall"), "rt_ffi_i64_to_val", sym("n")]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("tg"), 2],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_not_u8v_or_str"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("obj"), sym("i64"), [sym("-"), sym("w"), 2]],
                            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]]
                        ],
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
                                sym("progn"),
                                [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), sym("p")],
                                    [sym("i64->ptr"), [sym("+"), sym("obj"), 16]],
                                    sym("n")
                                ]
                            ]
                        ],
                        [sym("tailcall"), "rt_ffi_i64_to_val", sym("n")]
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
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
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
                [sym("if"), [sym(">"), sym("n"), 0], [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")]],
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
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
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
                            sym("let"),
                            [[sym("addr"), sym("i64"), [sym("+"), sym("p"), sym("n")]]],
                            [
                                sym("if"),
                                [sym("and"), [sym(">"), sym("n"), 0], [sym("u<"), sym("addr"), sym("p")]],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_ptr_ovf"]],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("addr")], 0]],
                                    0
                                ],
                                [sym("progn"), [sym("set!"), sym("found"), 1], [sym("break")]]
                            ]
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
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            [
                sym("let"),
                [
                    [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
                    [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("and"), [sym("or"), sym("wp"), sym("wo")], 7], 0],
                        [sym(">"), sym("wp"), 0]
                    ],
                    [
                        sym("let"),
                        [[sym("sum"), sym("i64"), [sym("+"), sym("wp"), sym("wo")]]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym(">"), sym("sum"), 0],
                                [
                                    sym("if"),
                                    [sym(">="), sym("wo"), 0],
                                    [sym(">="), sym("sum"), sym("wp")],
                                    [sym("<="), sym("sum"), sym("wp")]
                                ]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("x"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sar"), sym("sum"), 3]], 0]],
                                    [sym("s"), sym("i64"), [sym("shl"), sym("x"), 3]]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("sar"), sym("s"), 3], sym("x")],
                                    [sym("ret"), [sym("i64->val"), sym("s")]]
                                ],
                                [sym("tailcall"), "rt_i64_to_val", sym("x")]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
                    [sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("addr"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("x"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("addr")], 0]]],
                    [sym("tailcall"), "rt_ffi_i64_to_val", sym("x")]
                ]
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
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            [
                sym("let"),
                [
                    [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
                    [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]],
                    [sym("wv"), sym("i64"), [sym("val->i64"), sym("v")]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("and"), [sym("or"), [sym("or"), sym("wp"), sym("wo")], sym("wv")], 7], 0],
                        [sym(">"), sym("wp"), 0]
                    ],
                    [
                        sym("let"),
                        [[sym("sum"), sym("i64"), [sym("+"), sym("wp"), sym("wo")]]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym(">"), sym("sum"), 0],
                                [
                                    sym("if"),
                                    [sym(">="), sym("wo"), 0],
                                    [sym(">="), sym("sum"), sym("wp")],
                                    [sym("<="), sym("sum"), sym("wp")]
                                ]
                            ],
                            [
                                sym("progn"),
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("sar"), sym("sum"), 3]],
                                    0,
                                    [sym("sar"), sym("wv"), 3]
                                ],
                                [sym("ret"), [None]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
                    [sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("addr"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("x"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("v")]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("addr")], 0, sym("x")],
                    [sym("ret"), [None]]
                ]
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
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            [
                sym("let"),
                [
                    [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
                    [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("and"), [sym("or"), sym("wp"), sym("wo")], 7], 0],
                        [sym(">"), sym("wp"), 0]
                    ],
                    [
                        sym("let"),
                        [[sym("sum"), sym("i64"), [sym("+"), sym("wp"), sym("wo")]]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym(">"), sym("sum"), 0],
                                [
                                    sym("if"),
                                    [sym(">="), sym("wo"), 0],
                                    [sym(">="), sym("sum"), sym("wp")],
                                    [sym("<="), sym("sum"), sym("wp")]
                                ]
                            ],
                            [
                                sym("tailcall"),
                                "rt_f64_box",
                                [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("sar"), sym("sum"), 3]], 0]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
                    [sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("addr"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("x"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("addr")], 0]]],
                    [sym("tailcall"), "rt_f64_box", sym("x")]
                ]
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
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            [
                sym("let"),
                [
                    [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
                    [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("and"), [sym("or"), sym("wp"), sym("wo")], 7], 0],
                        [sym(">"), sym("wp"), 0]
                    ],
                    [
                        sym("let"),
                        [[sym("sum"), sym("i64"), [sym("+"), sym("wp"), sym("wo")]]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym(">"), sym("sum"), 0],
                                [
                                    sym("if"),
                                    [sym(">="), sym("wo"), 0],
                                    [sym(">="), sym("sum"), sym("wp")],
                                    [sym("<="), sym("sum"), sym("wp")]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("x"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("v")]]],
                                [sym("store"), sym("f64"), [sym("i64->ptr"), [sym("sar"), sym("sum"), 3]], 0, sym("x")],
                                [sym("ret"), [None]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
                    [sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("addr"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("x"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("v")]]],
                    [sym("store"), sym("f64"), [sym("i64->ptr"), sym("addr")], 0, sym("x")],
                    [sym("ret"), [None]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_read_u8",
            [[sym("pv"), sym("val")], [sym("offv"), sym("val")]],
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
                [
                    [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
                    [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("and"), [sym("or"), sym("wp"), sym("wo")], 7], 0],
                        [sym(">"), sym("wp"), 0]
                    ],
                    [
                        sym("let"),
                        [[sym("sum"), sym("i64"), [sym("+"), sym("wp"), sym("wo")]]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym(">"), sym("sum"), 0],
                                [
                                    sym("if"),
                                    [sym(">="), sym("wo"), 0],
                                    [sym(">="), sym("sum"), sym("wp")],
                                    [sym("<="), sym("sum"), sym("wp")]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("b"), sym("i8"), [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("sar"), sym("sum"), 3]], 0]]],
                                [sym("ret"), [sym("i64->val"), [sym("shl"), [sym("zext"), sym("i64"), sym("b")], 3]]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
                    [sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("addr"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("b"), sym("i8"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("addr")], 0]]],
                    [sym("ret"), [sym("i64->val"), [sym("shl"), [sym("zext"), sym("i64"), sym("b")], 3]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_write_u8",
            [[sym("pv"), sym("val")], [sym("offv"), sym("val")], [sym("bv"), sym("val")]],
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
                [
                    [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
                    [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("bv")]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("and"), [sym("or"), [sym("or"), sym("wp"), sym("wo")], sym("wb")], 7], 0],
                        [sym(">"), sym("wp"), 0]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("sum"), sym("i64"), [sym("+"), sym("wp"), sym("wo")]],
                            [sym("bi"), sym("i64"), [sym("sar"), sym("wb"), 3]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [
                                    sym("and"),
                                    [sym(">"), sym("sum"), 0],
                                    [
                                        sym("if"),
                                        [sym(">="), sym("wo"), 0],
                                        [sym(">="), sym("sum"), sym("wp")],
                                        [sym("<="), sym("sum"), sym("wp")]
                                    ]
                                ],
                                [sym("and"), [sym(">="), sym("bi"), 0], [sym("<="), sym("bi"), 255]]
                            ],
                            [
                                sym("progn"),
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), [sym("sar"), sym("sum"), 3]],
                                    0,
                                    [sym("trunc"), sym("i8"), sym("bi")]
                                ],
                                [sym("ret"), [None]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
                    [sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]],
                    [sym("bi"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("bv")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("addr"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("<"), sym("bi"), 0], [sym(">"), sym("bi"), 255]],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_int_ovf"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("addr")], 0, [sym("trunc"), sym("i8"), sym("bi")]],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_memcpy",
            [[sym("dstv"), sym("val")], [sym("srcv"), sym("val")], [sym("nv"), sym("val")]],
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
                [
                    [sym("wd"), sym("i64"), [sym("val->i64"), sym("dstv")]],
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("srcv")]],
                    [sym("wn"), sym("i64"), [sym("val->i64"), sym("nv")]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("and"), [sym("or"), [sym("or"), sym("wd"), sym("ws")], sym("wn")], 7], 0],
                        [
                            sym("and"),
                            [sym(">"), sym("wd"), 0],
                            [sym("and"), [sym(">"), sym("ws"), 0], [sym(">="), sym("wn"), 0]]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("d"), sym("i64"), [sym("sar"), sym("wd"), 3]],
                            [sym("s"), sym("i64"), [sym("sar"), sym("ws"), 3]],
                            [sym("n"), sym("i64"), [sym("sar"), sym("wn"), 3]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("u<="), sym("n"), 268435456],
                                [
                                    sym("and"),
                                    [sym("u>="), [sym("+"), sym("d"), sym("n")], sym("d")],
                                    [sym("u>="), [sym("+"), sym("s"), sym("n")], sym("s")]
                                ]
                            ],
                            [sym("tailcall"), "rt_ffi_memcpy_raw", sym("d"), sym("s"), sym("n")]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("d"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("dstv")]],
                    [sym("s"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("srcv")]],
                    [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("d"), 0], [sym("=="), sym("s"), 0]],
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
                    sym("if"),
                    [sym(">"), sym("n"), 0],
                    [
                        sym("progn"),
                        [sym("call"), "rt_ffi_ptr_add_raw", sym("d"), sym("n")],
                        [sym("call"), "rt_ffi_ptr_add_raw", sym("s"), sym("n")]
                    ]
                ],
                [sym("tailcall"), "rt_ffi_memcpy_raw", sym("d"), sym("s"), sym("n")]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_memset",
            [[sym("dstv"), sym("val")], [sym("bv"), sym("val")], [sym("nv"), sym("val")]],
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
                    [sym("d"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("dstv")]],
                    [sym("bi"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("bv")]],
                    [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("d"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("<"), sym("bi"), 0], [sym(">"), sym("bi"), 255]],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_int_ovf"]],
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
                    sym("if"),
                    [sym(">"), sym("n"), 0],
                    [
                        sym("progn"),
                        [sym("call"), "rt_ffi_ptr_add_raw", sym("d"), sym("n")],
                        [
                            sym("let"),
                            [
                                [sym("i"), sym("i64"), 0],
                                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("d")]],
                                [sym("bb"), sym("i8"), [sym("trunc"), sym("i8"), sym("bi")]]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("n")],
                                [sym("store"), sym("i8"), sym("dp"), sym("i"), sym("bb")],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ]
                    ]
                ],
                [sym("tailcall"), "rt_ffi_i64_to_val", sym("n")]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_read_f64_vec",
            [[sym("pv"), sym("val")], [sym("nv"), sym("val")]],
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
                    [sym("or"), [sym("<"), sym("n"), 0], [sym("u>"), sym("n"), 33554432]],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("n"), 0],
                    [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), [sym("shl"), sym("n"), 3]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("totb"), sym("i64"), [sym("+"), 16, [sym("shl"), sym("n"), 3]]],
                        [sym("raw"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                        [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("raw")]]
                    ],
                    [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 56]],
                    [sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                    [
                        sym("if"),
                        [sym(">"), sym("n"), 0],
                        [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("+"), sym("raw"), 16]],
                            [sym("i64->ptr"), sym("p")],
                            [sym("shl"), sym("n"), 3]
                        ]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("raw"), 5]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_read_f64_vec_into",
            [[sym("dstv"), sym("val")], [sym("pv"), sym("val")], [sym("nv"), sym("val")]],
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
                [[sym("wd"), sym("i64"), [sym("val->i64"), sym("dstv")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wd"), 7], 5],
                    [sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("wd")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("ov"), sym("i64"), [sym("-"), sym("wd"), 5]],
                        [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("hdr"), 248], 56],
                        [sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("wd")]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("nchk"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]],
                            [sym("dlen0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 8]]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("<"), sym("nchk"), 0], [sym("!="), sym("nchk"), sym("dlen0")]],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                                [sym("ret"), [None]]
                            ]
                        ]
                    ],
                    [sym("tailcall"), "rt_ffi_read_f64_vec", sym("pv"), sym("nv")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_fbip_ffi_read_f64_vec_into",
            [[sym("dstv"), sym("val")], [sym("pv"), sym("val")], [sym("nv"), sym("val")]],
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
                [[sym("wd"), sym("i64"), [sym("val->i64"), sym("dstv")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wd"), 7], 5],
                    [sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("wd")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("ov"), sym("i64"), [sym("-"), sym("wd"), 5]],
                        [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("hdr"), 248], 56],
                        [sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("wd")]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("nchk"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]],
                            [
                                sym("dlen0"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wd"), 5]], 8]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("<"), sym("nchk"), 0], [sym("!="), sym("nchk"), sym("dlen0")]],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                                [sym("ret"), [None]]
                            ]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                            [sym("ab"), sym("i64"), [sym("tc-load"), sym("arena-base")]],
                            [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                            [sym("lo"), sym("i64"), [sym("select"), [sym("u<"), sym("ns"), sym("ab")], sym("ab"), sym("ns")]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("or"), [sym("u<"), sym("ov"), sym("lo")], [sym("u>="), sym("ov"), sym("ne")]],
                                [
                                    sym("or"),
                                    [sym("!="), sym("ab"), 0],
                                    [sym("!="), [sym("tc-load"), sym("arena-depth")], 0],
                                    [
                                        sym("and"),
                                        [sym("!="), [sym("tc-load"), sym("sandbox")], 0],
                                        [sym("!="), [sym("tc-load"), sym("sandbox")], 3]
                                    ],
                                    [sym("u<"), sym("ov"), [sym("tc-load"), sym("old-start")]],
                                    [sym("u>="), sym("ov"), [sym("tc-load"), sym("old-bump")]]
                                ]
                            ],
                            [sym("tailcall"), "rt_ffi_read_f64_vec", sym("pv"), sym("nv")]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                            [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]],
                            [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 8]]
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
                            [sym("or"), [sym("<"), sym("n"), 0], [sym("!="), sym("n"), sym("dlen")]],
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
                                sym("progn"),
                                [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), [sym("shl"), sym("n"), 3]],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), [sym("+"), sym("ov"), 16]],
                                    [sym("i64->ptr"), sym("p")],
                                    [sym("shl"), sym("n"), 3]
                                ]
                            ]
                        ],
                        [sym("ret"), sym("dstv")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_write_f64_vec",
            [[sym("pv"), sym("val")], [sym("capv"), sym("val")], [sym("v"), sym("val")]],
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
                    [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("w"), 7], 5],
                        [sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("w")]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("ov"), sym("i64"), [sym("-"), sym("w"), 5]],
                            [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("hdr"), 248], 56],
                            [sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("w")]
                        ],
                        [
                            sym("let"),
                            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 8]]],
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
                                    sym("progn"),
                                    [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), [sym("shl"), sym("n"), 3]],
                                    [
                                        sym("memcpy"),
                                        [sym("i64->ptr"), sym("p")],
                                        [sym("i64->ptr"), [sym("+"), sym("ov"), 16]],
                                        [sym("shl"), sym("n"), 3]
                                    ]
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
            "rt_ffi_read_i64_vec",
            [[sym("pv"), sym("val")], [sym("nv"), sym("val")]],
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
                    [sym("or"), [sym("<"), sym("n"), 0], [sym("u>"), sym("n"), 33554432]],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("n"), 0],
                    [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), [sym("shl"), sym("n"), 3]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("totb"), sym("i64"), [sym("+"), 16, [sym("shl"), sym("n"), 3]]],
                        [sym("raw"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                        [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("raw")]]
                    ],
                    [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 136]],
                    [sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                    [
                        sym("if"),
                        [sym(">"), sym("n"), 0],
                        [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("+"), sym("raw"), 16]],
                            [sym("i64->ptr"), sym("p")],
                            [sym("shl"), sym("n"), 3]
                        ]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("raw"), 5]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_write_i64_vec",
            [[sym("pv"), sym("val")], [sym("capv"), sym("val")], [sym("v"), sym("val")]],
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
                    [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("w"), 7], 5],
                        [sym("tailcall"), "rt_w1d_err_not_i64v_val", sym("w")]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("ov"), sym("i64"), [sym("-"), sym("w"), 5]],
                            [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("hdr"), 248], 136],
                            [sym("tailcall"), "rt_w1d_err_not_i64v_val", sym("w")]
                        ],
                        [
                            sym("let"),
                            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 8]]],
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
                                    sym("progn"),
                                    [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), [sym("shl"), sym("n"), 3]],
                                    [
                                        sym("memcpy"),
                                        [sym("i64->ptr"), sym("p")],
                                        [sym("i64->ptr"), [sym("+"), sym("ov"), 16]],
                                        [sym("shl"), sym("n"), 3]
                                    ]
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
            "rt_pal_f64_dot_avx",
            [[sym("pa"), sym("ptr")], [sym("pb"), sym("ptr")], [sym("m"), sym("i64")]],
            sym("->"),
            [sym("f64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("x86-64"),
                    [
                        sym("let"),
                        [
                            [sym("y0"), [sym("vec"), sym("f64"), 4], [sym("vzero"), [sym("vec"), sym("f64"), 4]]],
                            [sym("y1"), [sym("vec"), sym("f64"), 4], [sym("vzero"), [sym("vec"), sym("f64"), 4]]],
                            [sym("y2"), [sym("vec"), sym("f64"), 4], [sym("vzero"), [sym("vec"), sym("f64"), 4]]],
                            [sym("y3"), [sym("vec"), sym("f64"), 4], [sym("vzero"), [sym("vec"), sym("f64"), 4]]],
                            [sym("ca"), sym("ptr"), sym("pa")],
                            [sym("cb"), sym("ptr"), sym("pb")],
                            [sym("k"), sym("i64"), 0],
                            [sym("lim16"), sym("i64"), [sym("and"), sym("m"), -16]],
                            [sym("lim32"), sym("i64"), [sym("and"), sym("m"), -32]],
                            [sym("res"), sym("f64"), [sym("f"), 0.0]]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("lim32")],
                            [
                                sym("set!"),
                                sym("y0"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 4], sym("ca"), 0],
                                    [sym("vload"), [sym("vec"), sym("f64"), 4], sym("cb"), 0],
                                    sym("y0")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("y1"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 4], sym("ca"), 32],
                                    [sym("vload"), [sym("vec"), sym("f64"), 4], sym("cb"), 32],
                                    sym("y1")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("y2"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 4], sym("ca"), 64],
                                    [sym("vload"), [sym("vec"), sym("f64"), 4], sym("cb"), 64],
                                    sym("y2")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("y3"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 4], sym("ca"), 96],
                                    [sym("vload"), [sym("vec"), sym("f64"), 4], sym("cb"), 96],
                                    sym("y3")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("y0"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 4], sym("ca"), 128],
                                    [sym("vload"), [sym("vec"), sym("f64"), 4], sym("cb"), 128],
                                    sym("y0")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("y1"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 4], sym("ca"), 160],
                                    [sym("vload"), [sym("vec"), sym("f64"), 4], sym("cb"), 160],
                                    sym("y1")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("y2"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 4], sym("ca"), 192],
                                    [sym("vload"), [sym("vec"), sym("f64"), 4], sym("cb"), 192],
                                    sym("y2")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("y3"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 4], sym("ca"), 224],
                                    [sym("vload"), [sym("vec"), sym("f64"), 4], sym("cb"), 224],
                                    sym("y3")
                                ]
                            ],
                            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 256]],
                            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 256]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 32]]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("k"), sym("lim16")],
                            [
                                sym("progn"),
                                [
                                    sym("set!"),
                                    sym("y0"),
                                    [
                                        sym("vfma"),
                                        [sym("vload"), [sym("vec"), sym("f64"), 4], sym("ca"), 0],
                                        [sym("vload"), [sym("vec"), sym("f64"), 4], sym("cb"), 0],
                                        sym("y0")
                                    ]
                                ],
                                [
                                    sym("set!"),
                                    sym("y1"),
                                    [
                                        sym("vfma"),
                                        [sym("vload"), [sym("vec"), sym("f64"), 4], sym("ca"), 32],
                                        [sym("vload"), [sym("vec"), sym("f64"), 4], sym("cb"), 32],
                                        sym("y1")
                                    ]
                                ],
                                [
                                    sym("set!"),
                                    sym("y2"),
                                    [
                                        sym("vfma"),
                                        [sym("vload"), [sym("vec"), sym("f64"), 4], sym("ca"), 64],
                                        [sym("vload"), [sym("vec"), sym("f64"), 4], sym("cb"), 64],
                                        sym("y2")
                                    ]
                                ],
                                [
                                    sym("set!"),
                                    sym("y3"),
                                    [
                                        sym("vfma"),
                                        [sym("vload"), [sym("vec"), sym("f64"), 4], sym("ca"), 96],
                                        [sym("vload"), [sym("vec"), sym("f64"), 4], sym("cb"), 96],
                                        sym("y3")
                                    ]
                                ],
                                [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 128]],
                                [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 128]],
                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 16]]
                            ]
                        ],
                        [sym("set!"), sym("y0"), [sym("vadd"), sym("y0"), sym("y1")]],
                        [sym("set!"), sym("y2"), [sym("vadd"), sym("y2"), sym("y3")]],
                        [sym("set!"), sym("y0"), [sym("vadd"), sym("y0"), sym("y2")]],
                        [
                            sym("while"),
                            [sym("<="), [sym("+"), sym("k"), 4], sym("m")],
                            [
                                sym("set!"),
                                sym("y0"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 4], sym("ca"), 0],
                                    [sym("vload"), [sym("vec"), sym("f64"), 4], sym("cb"), 0],
                                    sym("y0")
                                ]
                            ],
                            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 32]],
                            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 32]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 4]]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("hi"), [sym("vec"), sym("f64"), 2], [sym("vget"), [sym("vec"), sym("f64"), 2], sym("y0"), 1]],
                                [sym("lo"), [sym("vec"), sym("f64"), 2], [sym("vget"), [sym("vec"), sym("f64"), 2], sym("y0"), 0]]
                            ],
                            [sym("vzeroupper")],
                            [
                                sym("let"),
                                [[sym("x"), [sym("vec"), sym("f64"), 2], [sym("vadd"), sym("lo"), sym("hi")]]],
                                [
                                    sym("if"),
                                    [sym("<="), [sym("+"), sym("k"), 2], sym("m")],
                                    [
                                        sym("progn"),
                                        [
                                            sym("set!"),
                                            sym("x"),
                                            [
                                                sym("vadd"),
                                                sym("x"),
                                                [
                                                    sym("vmul"),
                                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 0]
                                                ]
                                            ]
                                        ],
                                        [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16]],
                                        [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16]],
                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 2]]
                                    ]
                                ],
                                [
                                    sym("set!"),
                                    sym("res"),
                                    [sym("fadd"), [sym("vget"), sym("f64"), sym("x"), 0], [sym("vget"), sym("f64"), sym("x"), 1]]
                                ],
                                [
                                    sym("if"),
                                    [sym("<"), sym("k"), sym("m")],
                                    [
                                        sym("set!"),
                                        sym("res"),
                                        [
                                            sym("fadd"),
                                            sym("res"),
                                            [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0], [sym("load"), sym("f64"), sym("cb"), 0]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("ret"), sym("res")]
                    ]
                ],
                [
                    sym("aarch64"),
                    [
                        sym("let"),
                        [
                            [sym("a0"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("b0"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("a1"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("b1"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("a2"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("b2"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("a3"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("b3"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("ca"), sym("ptr"), sym("pa")],
                            [sym("cb"), sym("ptr"), sym("pb")],
                            [sym("k"), sym("i64"), 0],
                            [sym("lim16"), sym("i64"), [sym("and"), sym("m"), -16]],
                            [sym("res"), sym("f64"), [sym("f"), 0.0]]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("lim16")],
                            [
                                sym("set!"),
                                sym("a0"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 0],
                                    sym("a0")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("b0"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 16],
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 16],
                                    sym("b0")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("a1"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 32],
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 32],
                                    sym("a1")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("b1"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 48],
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 48],
                                    sym("b1")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("a2"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 64],
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 64],
                                    sym("a2")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("b2"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 80],
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 80],
                                    sym("b2")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("a3"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 96],
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 96],
                                    sym("a3")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("b3"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 112],
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 112],
                                    sym("b3")
                                ]
                            ],
                            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 128]],
                            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 128]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 16]]
                        ],
                        [sym("set!"), sym("a0"), [sym("vadd"), sym("a0"), sym("a1")]],
                        [sym("set!"), sym("b0"), [sym("vadd"), sym("b0"), sym("b1")]],
                        [sym("set!"), sym("a2"), [sym("vadd"), sym("a2"), sym("a3")]],
                        [sym("set!"), sym("b2"), [sym("vadd"), sym("b2"), sym("b3")]],
                        [sym("set!"), sym("a0"), [sym("vadd"), sym("a0"), sym("a2")]],
                        [sym("set!"), sym("b0"), [sym("vadd"), sym("b0"), sym("b2")]],
                        [
                            sym("while"),
                            [sym("<="), [sym("+"), sym("k"), 4], sym("m")],
                            [
                                sym("set!"),
                                sym("a0"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 0],
                                    sym("a0")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("b0"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 16],
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 16],
                                    sym("b0")
                                ]
                            ],
                            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 32]],
                            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 32]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 4]]
                        ],
                        [
                            sym("let"),
                            [[sym("x"), [sym("vec"), sym("f64"), 2], [sym("vadd"), sym("a0"), sym("b0")]]],
                            [
                                sym("if"),
                                [sym("<="), [sym("+"), sym("k"), 2], sym("m")],
                                [
                                    sym("progn"),
                                    [
                                        sym("set!"),
                                        sym("x"),
                                        [
                                            sym("vadd"),
                                            sym("x"),
                                            [
                                                sym("vmul"),
                                                [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                                [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 0]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16]],
                                    [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16]],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 2]]
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("res"),
                                [sym("fadd"), [sym("vget"), sym("f64"), sym("x"), 0], [sym("vget"), sym("f64"), sym("x"), 1]]
                            ],
                            [
                                sym("if"),
                                [sym("<"), sym("k"), sym("m")],
                                [
                                    sym("set!"),
                                    sym("res"),
                                    [
                                        sym("fadd"),
                                        sym("res"),
                                        [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0], [sym("load"), sym("f64"), sym("cb"), 0]]
                                    ]
                                ]
                            ]
                        ],
                        [sym("ret"), sym("res")]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [
                            [sym("ca"), sym("ptr"), sym("pa")],
                            [sym("cb"), sym("ptr"), sym("pb")],
                            [sym("k"), sym("i64"), 0],
                            [sym("res"), sym("f64"), [sym("f"), 0.0]]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("m")],
                            [
                                sym("set!"),
                                sym("res"),
                                [
                                    sym("fadd"),
                                    sym("res"),
                                    [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0], [sym("load"), sym("f64"), sym("cb"), 0]]
                                ]
                            ],
                            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 8]],
                            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 8]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                        ],
                        [sym("ret"), sym("res")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_f64_dot_sse",
            [[sym("pa"), sym("ptr")], [sym("pb"), sym("ptr")], [sym("m"), sym("i64")]],
            sym("->"),
            [sym("f64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("x86-64"),
                    [
                        sym("let"),
                        [
                            [sym("x0"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("x1"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("x2"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("x3"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("ca"), sym("ptr"), sym("pa")],
                            [sym("cb"), sym("ptr"), sym("pb")],
                            [sym("k"), sym("i64"), 0],
                            [sym("lim8"), sym("i64"), [sym("and"), sym("m"), -8]],
                            [sym("res"), sym("f64"), [sym("f"), 0.0]]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("lim8")],
                            [
                                sym("set!"),
                                sym("x0"),
                                [
                                    sym("vadd"),
                                    sym("x0"),
                                    [
                                        sym("vmul"),
                                        [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                        [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 0]
                                    ]
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("x1"),
                                [
                                    sym("vadd"),
                                    sym("x1"),
                                    [
                                        sym("vmul"),
                                        [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 16],
                                        [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 16]
                                    ]
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("x2"),
                                [
                                    sym("vadd"),
                                    sym("x2"),
                                    [
                                        sym("vmul"),
                                        [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 32],
                                        [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 32]
                                    ]
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("x3"),
                                [
                                    sym("vadd"),
                                    sym("x3"),
                                    [
                                        sym("vmul"),
                                        [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 48],
                                        [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 48]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 64]],
                            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 64]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                        ],
                        [sym("set!"), sym("x0"), [sym("vadd"), sym("x0"), sym("x1")]],
                        [sym("set!"), sym("x2"), [sym("vadd"), sym("x2"), sym("x3")]],
                        [sym("set!"), sym("x0"), [sym("vadd"), sym("x0"), sym("x2")]],
                        [
                            sym("while"),
                            [sym("<="), [sym("+"), sym("k"), 2], sym("m")],
                            [
                                sym("set!"),
                                sym("x0"),
                                [
                                    sym("vadd"),
                                    sym("x0"),
                                    [
                                        sym("vmul"),
                                        [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                        [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 0]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16]],
                            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 2]]
                        ],
                        [
                            sym("set!"),
                            sym("res"),
                            [sym("fadd"), [sym("vget"), sym("f64"), sym("x0"), 0], [sym("vget"), sym("f64"), sym("x0"), 1]]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("k"), sym("m")],
                            [
                                sym("set!"),
                                sym("res"),
                                [
                                    sym("fadd"),
                                    sym("res"),
                                    [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0], [sym("load"), sym("f64"), sym("cb"), 0]]
                                ]
                            ]
                        ],
                        [sym("ret"), sym("res")]
                    ]
                ],
                [
                    sym("aarch64"),
                    [
                        sym("let"),
                        [
                            [sym("a0"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("b0"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("a1"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("b1"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("a2"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("b2"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("a3"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("b3"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("ca"), sym("ptr"), sym("pa")],
                            [sym("cb"), sym("ptr"), sym("pb")],
                            [sym("k"), sym("i64"), 0],
                            [sym("lim16"), sym("i64"), [sym("and"), sym("m"), -16]],
                            [sym("res"), sym("f64"), [sym("f"), 0.0]]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("lim16")],
                            [
                                sym("set!"),
                                sym("a0"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 0],
                                    sym("a0")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("b0"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 16],
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 16],
                                    sym("b0")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("a1"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 32],
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 32],
                                    sym("a1")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("b1"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 48],
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 48],
                                    sym("b1")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("a2"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 64],
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 64],
                                    sym("a2")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("b2"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 80],
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 80],
                                    sym("b2")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("a3"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 96],
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 96],
                                    sym("a3")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("b3"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 112],
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 112],
                                    sym("b3")
                                ]
                            ],
                            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 128]],
                            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 128]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 16]]
                        ],
                        [sym("set!"), sym("a0"), [sym("vadd"), sym("a0"), sym("a1")]],
                        [sym("set!"), sym("b0"), [sym("vadd"), sym("b0"), sym("b1")]],
                        [sym("set!"), sym("a2"), [sym("vadd"), sym("a2"), sym("a3")]],
                        [sym("set!"), sym("b2"), [sym("vadd"), sym("b2"), sym("b3")]],
                        [sym("set!"), sym("a0"), [sym("vadd"), sym("a0"), sym("a2")]],
                        [sym("set!"), sym("b0"), [sym("vadd"), sym("b0"), sym("b2")]],
                        [
                            sym("while"),
                            [sym("<="), [sym("+"), sym("k"), 4], sym("m")],
                            [
                                sym("set!"),
                                sym("a0"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 0],
                                    sym("a0")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("b0"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 16],
                                    [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 16],
                                    sym("b0")
                                ]
                            ],
                            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 32]],
                            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 32]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 4]]
                        ],
                        [
                            sym("let"),
                            [[sym("x"), [sym("vec"), sym("f64"), 2], [sym("vadd"), sym("a0"), sym("b0")]]],
                            [
                                sym("if"),
                                [sym("<="), [sym("+"), sym("k"), 2], sym("m")],
                                [
                                    sym("progn"),
                                    [
                                        sym("set!"),
                                        sym("x"),
                                        [
                                            sym("vadd"),
                                            sym("x"),
                                            [
                                                sym("vmul"),
                                                [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 0],
                                                [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 0]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16]],
                                    [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16]],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 2]]
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("res"),
                                [sym("fadd"), [sym("vget"), sym("f64"), sym("x"), 0], [sym("vget"), sym("f64"), sym("x"), 1]]
                            ],
                            [
                                sym("if"),
                                [sym("<"), sym("k"), sym("m")],
                                [
                                    sym("set!"),
                                    sym("res"),
                                    [
                                        sym("fadd"),
                                        sym("res"),
                                        [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0], [sym("load"), sym("f64"), sym("cb"), 0]]
                                    ]
                                ]
                            ]
                        ],
                        [sym("ret"), sym("res")]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [
                            [sym("ca"), sym("ptr"), sym("pa")],
                            [sym("cb"), sym("ptr"), sym("pb")],
                            [sym("k"), sym("i64"), 0],
                            [sym("res"), sym("f64"), [sym("f"), 0.0]]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("m")],
                            [
                                sym("set!"),
                                sym("res"),
                                [
                                    sym("fadd"),
                                    sym("res"),
                                    [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0], [sym("load"), sym("f64"), sym("cb"), 0]]
                                ]
                            ],
                            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 8]],
                            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 8]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                        ],
                        [sym("ret"), sym("res")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_f64_dot_norm_avx",
            [[sym("pa"), sym("ptr")], [sym("pb"), sym("ptr")], [sym("m"), sym("i64")]],
            sym("->"),
            [sym("f64"), sym("f64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("x86-64-pc-windows-msvc"),
                    [
                        sym("let"),
                        [
                            [sym("dres"), sym("f64"), [sym("call"), "rt_pal_f64_dot_avx", sym("pa"), sym("pb"), sym("m")]],
                            [sym("nres"), sym("f64"), [sym("call"), "rt_pal_f64_dot_avx", sym("pb"), sym("pb"), sym("m")]]
                        ],
                        [sym("ret"), sym("dres"), sym("nres")]
                    ]
                ],
                [
                    sym("x86-64"),
                    [
                        sym("let"),
                        [
                            [sym("d0"), [sym("vec"), sym("f64"), 4], [sym("vzero"), [sym("vec"), sym("f64"), 4]]],
                            [sym("d1"), [sym("vec"), sym("f64"), 4], [sym("vzero"), [sym("vec"), sym("f64"), 4]]],
                            [sym("d2"), [sym("vec"), sym("f64"), 4], [sym("vzero"), [sym("vec"), sym("f64"), 4]]],
                            [sym("d3"), [sym("vec"), sym("f64"), 4], [sym("vzero"), [sym("vec"), sym("f64"), 4]]],
                            [sym("n0"), [sym("vec"), sym("f64"), 4], [sym("vzero"), [sym("vec"), sym("f64"), 4]]],
                            [sym("n1"), [sym("vec"), sym("f64"), 4], [sym("vzero"), [sym("vec"), sym("f64"), 4]]],
                            [sym("n2"), [sym("vec"), sym("f64"), 4], [sym("vzero"), [sym("vec"), sym("f64"), 4]]],
                            [sym("n3"), [sym("vec"), sym("f64"), 4], [sym("vzero"), [sym("vec"), sym("f64"), 4]]],
                            [sym("ca"), sym("ptr"), sym("pa")],
                            [sym("cb"), sym("ptr"), sym("pb")],
                            [sym("k"), sym("i64"), 0],
                            [sym("lim16"), sym("i64"), [sym("and"), sym("m"), -16]],
                            [sym("dres"), sym("f64"), [sym("f"), 0.0]],
                            [sym("nres"), sym("f64"), [sym("f"), 0.0]]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("lim16")],
                            [
                                sym("let"),
                                [[sym("vb0"), [sym("vec"), sym("f64"), 4], [sym("vload"), [sym("vec"), sym("f64"), 4], sym("cb"), 0]]],
                                [
                                    sym("set!"),
                                    sym("d0"),
                                    [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 4], sym("ca"), 0], sym("vb0"), sym("d0")]
                                ],
                                [sym("set!"), sym("n0"), [sym("vfma"), sym("vb0"), sym("vb0"), sym("n0")]]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("vb1"),
                                        [sym("vec"), sym("f64"), 4],
                                        [sym("vload"), [sym("vec"), sym("f64"), 4], sym("cb"), 32]
                                    ]
                                ],
                                [
                                    sym("set!"),
                                    sym("d1"),
                                    [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 4], sym("ca"), 32], sym("vb1"), sym("d1")]
                                ],
                                [sym("set!"), sym("n1"), [sym("vfma"), sym("vb1"), sym("vb1"), sym("n1")]]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("vb2"),
                                        [sym("vec"), sym("f64"), 4],
                                        [sym("vload"), [sym("vec"), sym("f64"), 4], sym("cb"), 64]
                                    ]
                                ],
                                [
                                    sym("set!"),
                                    sym("d2"),
                                    [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 4], sym("ca"), 64], sym("vb2"), sym("d2")]
                                ],
                                [sym("set!"), sym("n2"), [sym("vfma"), sym("vb2"), sym("vb2"), sym("n2")]]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("vb3"),
                                        [sym("vec"), sym("f64"), 4],
                                        [sym("vload"), [sym("vec"), sym("f64"), 4], sym("cb"), 96]
                                    ]
                                ],
                                [
                                    sym("set!"),
                                    sym("d3"),
                                    [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 4], sym("ca"), 96], sym("vb3"), sym("d3")]
                                ],
                                [sym("set!"), sym("n3"), [sym("vfma"), sym("vb3"), sym("vb3"), sym("n3")]]
                            ],
                            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 128]],
                            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 128]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 16]]
                        ],
                        [sym("set!"), sym("d0"), [sym("vadd"), sym("d0"), sym("d1")]],
                        [sym("set!"), sym("d2"), [sym("vadd"), sym("d2"), sym("d3")]],
                        [sym("set!"), sym("d0"), [sym("vadd"), sym("d0"), sym("d2")]],
                        [sym("set!"), sym("n0"), [sym("vadd"), sym("n0"), sym("n1")]],
                        [sym("set!"), sym("n2"), [sym("vadd"), sym("n2"), sym("n3")]],
                        [sym("set!"), sym("n0"), [sym("vadd"), sym("n0"), sym("n2")]],
                        [
                            sym("while"),
                            [sym("<="), [sym("+"), sym("k"), 4], sym("m")],
                            [
                                sym("let"),
                                [[sym("vb"), [sym("vec"), sym("f64"), 4], [sym("vload"), [sym("vec"), sym("f64"), 4], sym("cb"), 0]]],
                                [
                                    sym("set!"),
                                    sym("d0"),
                                    [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 4], sym("ca"), 0], sym("vb"), sym("d0")]
                                ],
                                [sym("set!"), sym("n0"), [sym("vfma"), sym("vb"), sym("vb"), sym("n0")]]
                            ],
                            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 32]],
                            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 32]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 4]]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("dhi"), [sym("vec"), sym("f64"), 2], [sym("vget"), [sym("vec"), sym("f64"), 2], sym("d0"), 1]],
                                [sym("dlo"), [sym("vec"), sym("f64"), 2], [sym("vget"), [sym("vec"), sym("f64"), 2], sym("d0"), 0]],
                                [sym("nhi"), [sym("vec"), sym("f64"), 2], [sym("vget"), [sym("vec"), sym("f64"), 2], sym("n0"), 1]],
                                [sym("nlo"), [sym("vec"), sym("f64"), 2], [sym("vget"), [sym("vec"), sym("f64"), 2], sym("n0"), 0]]
                            ],
                            [sym("vzeroupper")],
                            [
                                sym("let"),
                                [
                                    [sym("dx"), [sym("vec"), sym("f64"), 2], [sym("vadd"), sym("dlo"), sym("dhi")]],
                                    [sym("nx"), [sym("vec"), sym("f64"), 2], [sym("vadd"), sym("nlo"), sym("nhi")]]
                                ],
                                [
                                    sym("if"),
                                    [sym("<="), [sym("+"), sym("k"), 2], sym("m")],
                                    [
                                        sym("let"),
                                        [[sym("vb"), [sym("vec"), sym("f64"), 2], [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 0]]],
                                        [
                                            sym("set!"),
                                            sym("dx"),
                                            [
                                                sym("vadd"),
                                                sym("dx"),
                                                [sym("vmul"), [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 0], sym("vb")]
                                            ]
                                        ],
                                        [sym("set!"), sym("nx"), [sym("vadd"), sym("nx"), [sym("vmul"), sym("vb"), sym("vb")]]],
                                        [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16]],
                                        [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16]],
                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 2]]
                                    ]
                                ],
                                [
                                    sym("set!"),
                                    sym("dres"),
                                    [sym("fadd"), [sym("vget"), sym("f64"), sym("dx"), 0], [sym("vget"), sym("f64"), sym("dx"), 1]]
                                ],
                                [
                                    sym("set!"),
                                    sym("nres"),
                                    [sym("fadd"), [sym("vget"), sym("f64"), sym("nx"), 0], [sym("vget"), sym("f64"), sym("nx"), 1]]
                                ],
                                [
                                    sym("if"),
                                    [sym("<"), sym("k"), sym("m")],
                                    [
                                        sym("let"),
                                        [[sym("sb"), sym("f64"), [sym("load"), sym("f64"), sym("cb"), 0]]],
                                        [
                                            sym("set!"),
                                            sym("dres"),
                                            [sym("fadd"), sym("dres"), [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0], sym("sb")]]
                                        ],
                                        [sym("set!"), sym("nres"), [sym("fadd"), sym("nres"), [sym("fmul"), sym("sb"), sym("sb")]]]
                                    ]
                                ]
                            ]
                        ],
                        [sym("ret"), sym("dres"), sym("nres")]
                    ]
                ],
                [
                    sym("aarch64"),
                    [
                        sym("let"),
                        [
                            [sym("d0"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("d1"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("d2"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("d3"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("n0"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("n1"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("n2"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("n3"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("ca"), sym("ptr"), sym("pa")],
                            [sym("cb"), sym("ptr"), sym("pb")],
                            [sym("k"), sym("i64"), 0],
                            [sym("lim8"), sym("i64"), [sym("and"), sym("m"), -8]],
                            [sym("dres"), sym("f64"), [sym("f"), 0.0]],
                            [sym("nres"), sym("f64"), [sym("f"), 0.0]]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("lim8")],
                            [
                                sym("let"),
                                [[sym("vb0"), [sym("vec"), sym("f64"), 2], [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 0]]],
                                [
                                    sym("set!"),
                                    sym("d0"),
                                    [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 0], sym("vb0"), sym("d0")]
                                ],
                                [sym("set!"), sym("n0"), [sym("vfma"), sym("vb0"), sym("vb0"), sym("n0")]]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("vb1"),
                                        [sym("vec"), sym("f64"), 2],
                                        [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 16]
                                    ]
                                ],
                                [
                                    sym("set!"),
                                    sym("d1"),
                                    [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 16], sym("vb1"), sym("d1")]
                                ],
                                [sym("set!"), sym("n1"), [sym("vfma"), sym("vb1"), sym("vb1"), sym("n1")]]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("vb2"),
                                        [sym("vec"), sym("f64"), 2],
                                        [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 32]
                                    ]
                                ],
                                [
                                    sym("set!"),
                                    sym("d2"),
                                    [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 32], sym("vb2"), sym("d2")]
                                ],
                                [sym("set!"), sym("n2"), [sym("vfma"), sym("vb2"), sym("vb2"), sym("n2")]]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("vb3"),
                                        [sym("vec"), sym("f64"), 2],
                                        [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 48]
                                    ]
                                ],
                                [
                                    sym("set!"),
                                    sym("d3"),
                                    [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 48], sym("vb3"), sym("d3")]
                                ],
                                [sym("set!"), sym("n3"), [sym("vfma"), sym("vb3"), sym("vb3"), sym("n3")]]
                            ],
                            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 64]],
                            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 64]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                        ],
                        [sym("set!"), sym("d0"), [sym("vadd"), sym("d0"), sym("d1")]],
                        [sym("set!"), sym("d2"), [sym("vadd"), sym("d2"), sym("d3")]],
                        [sym("set!"), sym("d0"), [sym("vadd"), sym("d0"), sym("d2")]],
                        [sym("set!"), sym("n0"), [sym("vadd"), sym("n0"), sym("n1")]],
                        [sym("set!"), sym("n2"), [sym("vadd"), sym("n2"), sym("n3")]],
                        [sym("set!"), sym("n0"), [sym("vadd"), sym("n0"), sym("n2")]],
                        [
                            sym("while"),
                            [sym("<="), [sym("+"), sym("k"), 2], sym("m")],
                            [
                                sym("let"),
                                [[sym("vb"), [sym("vec"), sym("f64"), 2], [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 0]]],
                                [
                                    sym("set!"),
                                    sym("d0"),
                                    [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 0], sym("vb"), sym("d0")]
                                ],
                                [sym("set!"), sym("n0"), [sym("vfma"), sym("vb"), sym("vb"), sym("n0")]]
                            ],
                            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16]],
                            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 2]]
                        ],
                        [
                            sym("set!"),
                            sym("dres"),
                            [sym("fadd"), [sym("vget"), sym("f64"), sym("d0"), 0], [sym("vget"), sym("f64"), sym("d0"), 1]]
                        ],
                        [
                            sym("set!"),
                            sym("nres"),
                            [sym("fadd"), [sym("vget"), sym("f64"), sym("n0"), 0], [sym("vget"), sym("f64"), sym("n0"), 1]]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("k"), sym("m")],
                            [
                                sym("let"),
                                [[sym("sb"), sym("f64"), [sym("load"), sym("f64"), sym("cb"), 0]]],
                                [
                                    sym("set!"),
                                    sym("dres"),
                                    [sym("fadd"), sym("dres"), [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0], sym("sb")]]
                                ],
                                [sym("set!"), sym("nres"), [sym("fadd"), sym("nres"), [sym("fmul"), sym("sb"), sym("sb")]]]
                            ]
                        ],
                        [sym("ret"), sym("dres"), sym("nres")]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [
                            [sym("ca"), sym("ptr"), sym("pa")],
                            [sym("cb"), sym("ptr"), sym("pb")],
                            [sym("k"), sym("i64"), 0],
                            [sym("dres"), sym("f64"), [sym("f"), 0.0]],
                            [sym("nres"), sym("f64"), [sym("f"), 0.0]]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("m")],
                            [
                                sym("let"),
                                [[sym("sb"), sym("f64"), [sym("load"), sym("f64"), sym("cb"), 0]]],
                                [
                                    sym("set!"),
                                    sym("dres"),
                                    [sym("fadd"), sym("dres"), [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0], sym("sb")]]
                                ],
                                [sym("set!"), sym("nres"), [sym("fadd"), sym("nres"), [sym("fmul"), sym("sb"), sym("sb")]]]
                            ],
                            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 8]],
                            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 8]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                        ],
                        [sym("ret"), sym("dres"), sym("nres")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_f64_dot_norm_sse",
            [[sym("pa"), sym("ptr")], [sym("pb"), sym("ptr")], [sym("m"), sym("i64")]],
            sym("->"),
            [sym("f64"), sym("f64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("x86-64"),
                    [
                        sym("let"),
                        [
                            [sym("d0"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("d1"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("n0"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("n1"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("ca"), sym("ptr"), sym("pa")],
                            [sym("cb"), sym("ptr"), sym("pb")],
                            [sym("k"), sym("i64"), 0],
                            [sym("lim4"), sym("i64"), [sym("and"), sym("m"), -4]],
                            [sym("dres"), sym("f64"), [sym("f"), 0.0]],
                            [sym("nres"), sym("f64"), [sym("f"), 0.0]]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("lim4")],
                            [
                                sym("let"),
                                [[sym("vb0"), [sym("vec"), sym("f64"), 2], [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 0]]],
                                [
                                    sym("set!"),
                                    sym("d0"),
                                    [
                                        sym("vadd"),
                                        sym("d0"),
                                        [sym("vmul"), [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 0], sym("vb0")]
                                    ]
                                ],
                                [sym("set!"), sym("n0"), [sym("vadd"), sym("n0"), [sym("vmul"), sym("vb0"), sym("vb0")]]]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("vb1"),
                                        [sym("vec"), sym("f64"), 2],
                                        [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 16]
                                    ]
                                ],
                                [
                                    sym("set!"),
                                    sym("d1"),
                                    [
                                        sym("vadd"),
                                        sym("d1"),
                                        [sym("vmul"), [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 16], sym("vb1")]
                                    ]
                                ],
                                [sym("set!"), sym("n1"), [sym("vadd"), sym("n1"), [sym("vmul"), sym("vb1"), sym("vb1")]]]
                            ],
                            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 32]],
                            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 32]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 4]]
                        ],
                        [sym("set!"), sym("d0"), [sym("vadd"), sym("d0"), sym("d1")]],
                        [sym("set!"), sym("n0"), [sym("vadd"), sym("n0"), sym("n1")]],
                        [
                            sym("if"),
                            [sym("<="), [sym("+"), sym("k"), 2], sym("m")],
                            [
                                sym("let"),
                                [[sym("vb"), [sym("vec"), sym("f64"), 2], [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 0]]],
                                [
                                    sym("set!"),
                                    sym("d0"),
                                    [
                                        sym("vadd"),
                                        sym("d0"),
                                        [sym("vmul"), [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 0], sym("vb")]
                                    ]
                                ],
                                [sym("set!"), sym("n0"), [sym("vadd"), sym("n0"), [sym("vmul"), sym("vb"), sym("vb")]]],
                                [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16]],
                                [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16]],
                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 2]]
                            ]
                        ],
                        [
                            sym("set!"),
                            sym("dres"),
                            [sym("fadd"), [sym("vget"), sym("f64"), sym("d0"), 0], [sym("vget"), sym("f64"), sym("d0"), 1]]
                        ],
                        [
                            sym("set!"),
                            sym("nres"),
                            [sym("fadd"), [sym("vget"), sym("f64"), sym("n0"), 0], [sym("vget"), sym("f64"), sym("n0"), 1]]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("k"), sym("m")],
                            [
                                sym("let"),
                                [[sym("sb"), sym("f64"), [sym("load"), sym("f64"), sym("cb"), 0]]],
                                [
                                    sym("set!"),
                                    sym("dres"),
                                    [sym("fadd"), sym("dres"), [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0], sym("sb")]]
                                ],
                                [sym("set!"), sym("nres"), [sym("fadd"), sym("nres"), [sym("fmul"), sym("sb"), sym("sb")]]]
                            ]
                        ],
                        [sym("ret"), sym("dres"), sym("nres")]
                    ]
                ],
                [
                    sym("aarch64"),
                    [
                        sym("let"),
                        [
                            [sym("d0"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("d1"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("d2"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("d3"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("n0"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("n1"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("n2"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("n3"), [sym("vec"), sym("f64"), 2], [sym("vzero"), [sym("vec"), sym("f64"), 2]]],
                            [sym("ca"), sym("ptr"), sym("pa")],
                            [sym("cb"), sym("ptr"), sym("pb")],
                            [sym("k"), sym("i64"), 0],
                            [sym("lim8"), sym("i64"), [sym("and"), sym("m"), -8]],
                            [sym("dres"), sym("f64"), [sym("f"), 0.0]],
                            [sym("nres"), sym("f64"), [sym("f"), 0.0]]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("lim8")],
                            [
                                sym("let"),
                                [[sym("vb0"), [sym("vec"), sym("f64"), 2], [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 0]]],
                                [
                                    sym("set!"),
                                    sym("d0"),
                                    [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 0], sym("vb0"), sym("d0")]
                                ],
                                [sym("set!"), sym("n0"), [sym("vfma"), sym("vb0"), sym("vb0"), sym("n0")]]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("vb1"),
                                        [sym("vec"), sym("f64"), 2],
                                        [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 16]
                                    ]
                                ],
                                [
                                    sym("set!"),
                                    sym("d1"),
                                    [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 16], sym("vb1"), sym("d1")]
                                ],
                                [sym("set!"), sym("n1"), [sym("vfma"), sym("vb1"), sym("vb1"), sym("n1")]]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("vb2"),
                                        [sym("vec"), sym("f64"), 2],
                                        [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 32]
                                    ]
                                ],
                                [
                                    sym("set!"),
                                    sym("d2"),
                                    [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 32], sym("vb2"), sym("d2")]
                                ],
                                [sym("set!"), sym("n2"), [sym("vfma"), sym("vb2"), sym("vb2"), sym("n2")]]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("vb3"),
                                        [sym("vec"), sym("f64"), 2],
                                        [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 48]
                                    ]
                                ],
                                [
                                    sym("set!"),
                                    sym("d3"),
                                    [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 48], sym("vb3"), sym("d3")]
                                ],
                                [sym("set!"), sym("n3"), [sym("vfma"), sym("vb3"), sym("vb3"), sym("n3")]]
                            ],
                            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 64]],
                            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 64]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                        ],
                        [sym("set!"), sym("d0"), [sym("vadd"), sym("d0"), sym("d1")]],
                        [sym("set!"), sym("d2"), [sym("vadd"), sym("d2"), sym("d3")]],
                        [sym("set!"), sym("d0"), [sym("vadd"), sym("d0"), sym("d2")]],
                        [sym("set!"), sym("n0"), [sym("vadd"), sym("n0"), sym("n1")]],
                        [sym("set!"), sym("n2"), [sym("vadd"), sym("n2"), sym("n3")]],
                        [sym("set!"), sym("n0"), [sym("vadd"), sym("n0"), sym("n2")]],
                        [
                            sym("while"),
                            [sym("<="), [sym("+"), sym("k"), 2], sym("m")],
                            [
                                sym("let"),
                                [[sym("vb"), [sym("vec"), sym("f64"), 2], [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cb"), 0]]],
                                [
                                    sym("set!"),
                                    sym("d0"),
                                    [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 2], sym("ca"), 0], sym("vb"), sym("d0")]
                                ],
                                [sym("set!"), sym("n0"), [sym("vfma"), sym("vb"), sym("vb"), sym("n0")]]
                            ],
                            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16]],
                            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 2]]
                        ],
                        [
                            sym("set!"),
                            sym("dres"),
                            [sym("fadd"), [sym("vget"), sym("f64"), sym("d0"), 0], [sym("vget"), sym("f64"), sym("d0"), 1]]
                        ],
                        [
                            sym("set!"),
                            sym("nres"),
                            [sym("fadd"), [sym("vget"), sym("f64"), sym("n0"), 0], [sym("vget"), sym("f64"), sym("n0"), 1]]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("k"), sym("m")],
                            [
                                sym("let"),
                                [[sym("sb"), sym("f64"), [sym("load"), sym("f64"), sym("cb"), 0]]],
                                [
                                    sym("set!"),
                                    sym("dres"),
                                    [sym("fadd"), sym("dres"), [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0], sym("sb")]]
                                ],
                                [sym("set!"), sym("nres"), [sym("fadd"), sym("nres"), [sym("fmul"), sym("sb"), sym("sb")]]]
                            ]
                        ],
                        [sym("ret"), sym("dres"), sym("nres")]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [
                            [sym("ca"), sym("ptr"), sym("pa")],
                            [sym("cb"), sym("ptr"), sym("pb")],
                            [sym("k"), sym("i64"), 0],
                            [sym("dres"), sym("f64"), [sym("f"), 0.0]],
                            [sym("nres"), sym("f64"), [sym("f"), 0.0]]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("m")],
                            [
                                sym("let"),
                                [[sym("sb"), sym("f64"), [sym("load"), sym("f64"), sym("cb"), 0]]],
                                [
                                    sym("set!"),
                                    sym("dres"),
                                    [sym("fadd"), sym("dres"), [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0], sym("sb")]]
                                ],
                                [sym("set!"), sym("nres"), [sym("fadd"), sym("nres"), [sym("fmul"), sym("sb"), sym("sb")]]]
                            ],
                            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 8]],
                            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 8]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                        ],
                        [sym("ret"), sym("dres"), sym("nres")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_f64_box2",
            [[sym("x"), sym("f64")], [sym("y"), sym("f64")]],
            sym("->"),
            [sym("val"), sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [[sym("cur"), sym("i64"), [sym("hp-get")]], [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), 32]]],
                [
                    sym("if"),
                    [sym("u<="), sym("nxt"), [sym("hl-get")]],
                    [
                        sym("progn"),
                        [sym("hp-set"), sym("nxt")],
                        [
                            sym("let"),
                            [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                            [sym("store"), sym("i64"), sym("pp"), 0, 4312],
                            [sym("store"), sym("f64"), sym("pp"), 8, sym("x")],
                            [sym("store"), sym("i64"), sym("pp"), 16, 4312],
                            [sym("store"), sym("f64"), sym("pp"), 24, sym("y")],
                            [
                                sym("ret"),
                                [sym("i64->val"), [sym("or"), sym("cur"), 5]],
                                [sym("i64->val"), [sym("or"), [sym("+"), sym("cur"), 16], 5]]
                            ]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("xb"), sym("i64"), [sym("f64->bits"), sym("x")]],
                            [sym("yb"), sym("i64"), [sym("f64->bits"), sym("y")]],
                            [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 32]],
                            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                        ],
                        [sym("store"), sym("i64"), sym("pp"), 0, 4312],
                        [sym("store"), sym("i64"), sym("pp"), 8, sym("xb")],
                        [sym("store"), sym("i64"), sym("pp"), 16, 4312],
                        [sym("store"), sym("i64"), sym("pp"), 24, sym("yb")],
                        [
                            sym("ret"),
                            [sym("i64->val"), [sym("or"), sym("p"), 5]],
                            [sym("i64->val"), [sym("or"), [sym("+"), sym("p"), 16], 5]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_f64_dot_ptr",
            [[sym("ap"), sym("val")], [sym("bp"), sym("val")], [sym("nv"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), [sym("tc-load"), sym("sandbox")], 0],
                [sym("call-void"), "rt_w1s_chk_cap", 512]
            ],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("ap")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("bp")]],
                    [sym("wn"), sym("i64"), [sym("val->i64"), sym("nv")]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("and"), [sym("or"), sym("wa"), [sym("or"), sym("wb"), sym("wn")]], 7], 0],
                        [sym(">="), [sym("or"), sym("wa"), sym("wb")], 0]
                    ],
                    [
                        sym("let"),
                        [[sym("n"), sym("i64"), [sym("sar"), sym("wn"), 3]]],
                        [
                            sym("if"),
                            [sym("or"), [sym("<"), sym("n"), 0], [sym("u>"), sym("n"), 268435456]],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("n"), 0], [sym("tailcall"), "rt_f64_box", [sym("f"), 0.0]]],
                        [
                            sym("let"),
                            [
                                [sym("a"), sym("i64"), [sym("sar"), sym("wa"), 3]],
                                [sym("b"), sym("i64"), [sym("sar"), sym("wb"), 3]]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("=="), sym("a"), 0], [sym("=="), sym("b"), 0]],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym(">="), sym("n"), 4],
                                    [
                                        sym("!="),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                        0
                                    ]
                                ],
                                [
                                    sym("tailcall"),
                                    "rt_f64_box",
                                    [
                                        sym("call"),
                                        "rt_pal_f64_dot_avx",
                                        [sym("i64->ptr"), sym("a")],
                                        [sym("i64->ptr"), sym("b")],
                                        sym("n")
                                    ]
                                ],
                                [
                                    sym("tailcall"),
                                    "rt_f64_box",
                                    [
                                        sym("call"),
                                        "rt_pal_f64_dot_sse",
                                        [sym("i64->ptr"), sym("a")],
                                        [sym("i64->ptr"), sym("b")],
                                        sym("n")
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("a"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("ap")]],
                    [sym("b"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("bp")]],
                    [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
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
                [sym("if"), [sym("=="), sym("n"), 0], [sym("tailcall"), "rt_f64_box", [sym("f"), 0.0]]],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("a"), 0], [sym("=="), sym("b"), 0]],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym(">="), sym("n"), 4],
                        [
                            sym("!="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                            0
                        ]
                    ],
                    [
                        sym("tailcall"),
                        "rt_f64_box",
                        [
                            sym("call"),
                            "rt_pal_f64_dot_avx",
                            [sym("i64->ptr"), sym("a")],
                            [sym("i64->ptr"), sym("b")],
                            sym("n")
                        ]
                    ],
                    [
                        sym("tailcall"),
                        "rt_f64_box",
                        [
                            sym("call"),
                            "rt_pal_f64_dot_sse",
                            [sym("i64->ptr"), sym("a")],
                            [sym("i64->ptr"), sym("b")],
                            sym("n")
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_f64_dot_norm_ptr",
            [[sym("ap"), sym("val")], [sym("bp"), sym("val")], [sym("nv"), sym("val")]],
            sym("->"),
            [sym("val"), sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), [sym("tc-load"), sym("sandbox")], 0],
                [sym("call-void"), "rt_w1s_chk_cap", 512]
            ],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("ap")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("bp")]],
                    [sym("wn"), sym("i64"), [sym("val->i64"), sym("nv")]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("and"), [sym("or"), sym("wa"), [sym("or"), sym("wb"), sym("wn")]], 7], 0],
                        [sym(">="), [sym("or"), sym("wa"), sym("wb")], 0]
                    ],
                    [
                        sym("let"),
                        [[sym("n"), sym("i64"), [sym("sar"), sym("wn"), 3]]],
                        [
                            sym("if"),
                            [sym("or"), [sym("<"), sym("n"), 0], [sym("u>"), sym("n"), 268435456]],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                                [sym("ret"), [None], [None]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("n"), 0],
                            [sym("tailcall"), "rt_pal_f64_box2", [sym("f"), 0.0], [sym("f"), 0.0]]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("a"), sym("i64"), [sym("sar"), sym("wa"), 3]],
                                [sym("b"), sym("i64"), [sym("sar"), sym("wb"), 3]]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("=="), sym("a"), 0], [sym("=="), sym("b"), 0]],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
                                    [sym("ret"), [None], [None]]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym(">="), sym("n"), 4],
                                    [
                                        sym("!="),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                        0
                                    ]
                                ],
                                [
                                    sym("let-mv"),
                                    [[sym("d"), sym("f64")], [sym("n2"), sym("f64")]],
                                    [
                                        sym("call"),
                                        "rt_pal_f64_dot_norm_avx",
                                        [sym("i64->ptr"), sym("a")],
                                        [sym("i64->ptr"), sym("b")],
                                        sym("n")
                                    ],
                                    [sym("tailcall"), "rt_pal_f64_box2", sym("d"), sym("n2")]
                                ],
                                [
                                    sym("let-mv"),
                                    [[sym("d"), sym("f64")], [sym("n2"), sym("f64")]],
                                    [
                                        sym("call"),
                                        "rt_pal_f64_dot_norm_sse",
                                        [sym("i64->ptr"), sym("a")],
                                        [sym("i64->ptr"), sym("b")],
                                        sym("n")
                                    ],
                                    [sym("tailcall"), "rt_pal_f64_box2", sym("d"), sym("n2")]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("a"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("ap")]],
                    [sym("b"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("bp")]],
                    [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("<"), sym("n"), 0], [sym("u>"), sym("n"), 268435456]],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                        [sym("ret"), [None], [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("n"), 0],
                    [sym("tailcall"), "rt_pal_f64_box2", [sym("f"), 0.0], [sym("f"), 0.0]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("a"), 0], [sym("=="), sym("b"), 0]],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
                        [sym("ret"), [None], [None]]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym(">="), sym("n"), 4],
                        [
                            sym("!="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                            0
                        ]
                    ],
                    [
                        sym("let-mv"),
                        [[sym("d"), sym("f64")], [sym("n2"), sym("f64")]],
                        [
                            sym("call"),
                            "rt_pal_f64_dot_norm_avx",
                            [sym("i64->ptr"), sym("a")],
                            [sym("i64->ptr"), sym("b")],
                            sym("n")
                        ],
                        [sym("tailcall"), "rt_pal_f64_box2", sym("d"), sym("n2")]
                    ],
                    [
                        sym("let-mv"),
                        [[sym("d"), sym("f64")], [sym("n2"), sym("f64")]],
                        [
                            sym("call"),
                            "rt_pal_f64_dot_norm_sse",
                            [sym("i64->ptr"), sym("a")],
                            [sym("i64->ptr"), sym("b")],
                            sym("n")
                        ],
                        [sym("tailcall"), "rt_pal_f64_box2", sym("d"), sym("n2")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_alloc_buf",
            [[sym("nv"), sym("val")]],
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
                [[sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]],
                [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("n"), 0], [sym("u>"), sym("n"), 268435456]],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("sz"), sym("i64"), [sym("and"), [sym("+"), sym("n"), 4095], -4096]],
                        [sym("m"), sym("i64"), [sym("call"), "rt_pal_mmap_anon", sym("sz")]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                        [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [None]]]
                    ],
                    [sym("tailcall"), "rt_ffi_u64_to_val", sym("m")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_free_buf",
            [[sym("pv"), sym("val")], [sym("nv"), sym("val")]],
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
                    [sym("or"), [sym("<="), sym("n"), 0], [sym("u>"), sym("n"), 268435456]],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("sz"), sym("i64"), [sym("and"), [sym("+"), sym("n"), 4095], -4096]]],
                    [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("sz")],
                    [sym("call"), "rt_pal_munmap", sym("p"), sym("sz")],
                    [sym("ret"), [None]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_sys_fd_read_ptr",
            [[sym("fdv"), sym("val")], [sym("pv"), sym("val")], [sym("nv"), sym("val")]],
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
                    [sym("fd"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("fdv")]],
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
                    sym("if"),
                    [sym("or"), [sym("<"), sym("fd"), 0], [sym(">"), sym("fd"), 2147483647]],
                    [sym("tailcall"), "rt_ffi_i64_to_val", -9]
                ],
                [sym("if"), [sym("=="), sym("n"), 0], [sym("tailcall"), "rt_ffi_i64_to_val", 0]],
                [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")],
                [
                    sym("let"),
                    [[sym("r"), sym("i64"), -4]],
                    [
                        sym("while"),
                        [sym("=="), sym("r"), -4],
                        [sym("set!"), sym("r"), [sym("call"), "rt_pal_read", sym("fd"), sym("p"), sym("n")]]
                    ],
                    [sym("tailcall"), "rt_ffi_i64_to_val", sym("r")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_sys_fd_read_exact_ptr",
            [[sym("fdv"), sym("val")], [sym("pv"), sym("val")], [sym("nv"), sym("val")]],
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
                    [sym("fd"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("fdv")]],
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
                    sym("if"),
                    [sym("or"), [sym("<"), sym("fd"), 0], [sym(">"), sym("fd"), 2147483647]],
                    [sym("tailcall"), "rt_ffi_i64_to_val", -9]
                ],
                [sym("if"), [sym("=="), sym("n"), 0], [sym("tailcall"), "rt_ffi_i64_to_val", 0]],
                [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")],
                [
                    sym("let"),
                    [[sym("got"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("got"), sym("n")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("r"),
                                    sym("i64"),
                                    [
                                        sym("call"),
                                        "rt_pal_read",
                                        sym("fd"),
                                        [sym("+"), sym("p"), sym("got")],
                                        [sym("-"), sym("n"), sym("got")]
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("=="), sym("r"), -4], [sym("continue")]],
                            [sym("if"), [sym("<"), sym("r"), 0], [sym("tailcall"), "rt_ffi_i64_to_val", sym("r")]],
                            [
                                sym("if"),
                                [sym("=="), sym("r"), 0],
                                [
                                    sym("if"),
                                    [sym("=="), sym("got"), 0],
                                    [sym("tailcall"), "rt_ffi_i64_to_val", 0],
                                    [sym("tailcall"), "rt_ffi_i64_to_val", -1]
                                ]
                            ],
                            [sym("set!"), sym("got"), [sym("+"), sym("got"), sym("r")]]
                        ]
                    ],
                    [sym("tailcall"), "rt_ffi_i64_to_val", sym("got")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_sys_fd_write_ptr",
            [[sym("fdv"), sym("val")], [sym("pv"), sym("val")], [sym("nv"), sym("val")]],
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
                    [sym("fd"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("fdv")]],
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
                    sym("if"),
                    [sym("or"), [sym("<"), sym("fd"), 0], [sym(">"), sym("fd"), 2147483647]],
                    [sym("tailcall"), "rt_ffi_i64_to_val", -9]
                ],
                [sym("if"), [sym("=="), sym("n"), 0], [sym("tailcall"), "rt_ffi_i64_to_val", 0]],
                [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")],
                [
                    sym("let"),
                    [[sym("sent"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("sent"), sym("n")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("w"),
                                    sym("i64"),
                                    [
                                        sym("call"),
                                        "rt_pal_write",
                                        sym("fd"),
                                        [sym("+"), sym("p"), sym("sent")],
                                        [sym("-"), sym("n"), sym("sent")]
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("=="), sym("w"), -4], [sym("continue")]],
                            [sym("if"), [sym("<"), sym("w"), 0], [sym("tailcall"), "rt_ffi_i64_to_val", sym("w")]],
                            [sym("if"), [sym("=="), sym("w"), 0], [sym("tailcall"), "rt_ffi_i64_to_val", -5]],
                            [sym("set!"), sym("sent"), [sym("+"), sym("sent"), sym("w")]]
                        ]
                    ],
                    [sym("tailcall"), "rt_ffi_i64_to_val", sym("sent")]
                ]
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
            "rt_lib_free_scratch",
            [[sym("sc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("if"), [sym("=="), sym("sc"), 0], [sym("ret")]],
            [
                sym("let"),
                [
                    [sym("ns"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 0]],
                    [sym("nsz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 16]],
                    [sym("os"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 24]],
                    [sym("oe"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 32]],
                    [sym("rb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 48]],
                    [sym("rcap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 56]],
                    [
                        sym("nc"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2152]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("ns"), 0], [sym(">"), sym("nsz"), 0]],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("ns"), sym("nsz")]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("os"), 0], [sym("u>"), sym("oe"), sym("os")]],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("os"), [sym("-"), sym("oe"), sym("os")]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("rb"), 0], [sym(">"), sym("rcap"), 0]],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("rb"), [sym("shl"), sym("rcap"), 3]]
                ],
                [sym("if"), [sym("u>"), sym("nc"), 64], [sym("set!"), sym("nc"), 64]],
                [
                    sym("let"),
                    [[sym("ci"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("ci"), sym("nc")],
                        [
                            sym("let*"),
                            [
                                [sym("slot"), sym("i64"), [sym("+"), [sym("+"), sym("sc"), 2160], [sym("shl"), sym("ci"), 3]]],
                                [sym("ch"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("ch"), 0],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0, 0],
                                    [sym("call-void"), "rt_pal_munmap_raw", sym("ch"), 16384]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1]]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 8, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 24, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 32, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 48, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 56, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2136]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2144]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2152]], 0, 0]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_release_msgs",
            [[sym("head"), sym("i64")]],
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
                            [sym("cur"), sym("i64"), sym("head")],
                            [sym("oh"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_orphan_msgs"]]]
                        ],
                        [
                            sym("while"),
                            [sym("and"), [sym("!="), sym("cur"), 0], [sym("!="), sym("cur"), 1]],
                            [
                                sym("let"),
                                [
                                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                    [sym("fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16]],
                                    [sym("ab"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("fl"), 3746994889972252672], 0],
                                    [
                                        sym("let"),
                                        [[sym("done"), sym("i64"), 0]],
                                        [
                                            sym("while"),
                                            [sym("=="), sym("done"), 0],
                                            [
                                                sym("let"),
                                                [[sym("old"), sym("i64"), [sym("load-acq"), sym("i64"), sym("oh"), 0]]],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, sym("old")],
                                                [
                                                    sym("let-mv"),
                                                    [[sym("o2"), sym("i64")], [sym("ok"), sym("b1")]],
                                                    [sym("cas"), sym("i64"), sym("oh"), 0, sym("old"), sym("cur")],
                                                    [sym("if"), sym("ok"), [sym("set!"), sym("done"), 1]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("ab"), 0],
                                        [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("ab")]
                                    ]
                                ],
                                [sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ]
                    ],
                    [sym("ret")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_drain_orphans",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [[sym("oh"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_orphan_msgs"]]]],
                        [sym("if"), [sym("=="), [sym("load-acq"), sym("i64"), sym("oh"), 0], 0], [sym("ret")]],
                        [
                            sym("let"),
                            [[sym("cur"), sym("i64"), [sym("xchg"), sym("i64"), sym("oh"), 0, 0]]],
                            [
                                sym("while"),
                                [sym("!="), sym("cur"), 0],
                                [
                                    sym("let"),
                                    [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                                    [sym("call-void"), "rt_w2p_msg_free", sym("cur")],
                                    [sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_free_orphans_raw",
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
                                [sym("xchg"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_orphan_msgs"]], 0, 0]
                            ],
                            [sym("nsz"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1], 16384, 4096]]
                        ],
                        [
                            sym("while"),
                            [sym("!="), sym("cur"), 0],
                            [
                                sym("let"),
                                [
                                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                    [sym("ab"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                                ],
                                [
                                    sym("if"),
                                    [sym(">="), sym("ab"), sym("nsz")],
                                    [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("ab")]
                                ],
                                [sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ]
                    ],
                    [sym("ret")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_actor_detach",
            [[sym("act"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("portable"),
                    [sym("if"), [sym("=="), sym("act"), 0], [sym("ret")]],
                    [
                        sym("let*"),
                        [
                            [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]],
                            [sym("lid"), sym("i64"), [sym("and"), [sym("load"), sym("i64"), sym("ap"), 0], 4294967295]],
                            [sym("alp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_actor_lock"]]],
                            [
                                sym("slot"),
                                sym("ptr"),
                                [
                                    sym("i64->ptr"),
                                    [sym("+"), [sym("sym-addr"), "rt_actor_buckets"], [sym("shl"), [sym("and"), sym("lid"), 1023], 3]]
                                ]
                            ],
                            [sym("mlp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("act"), 48]]]
                        ],
                        [sym("while"), [sym("!="), [sym("xchg"), sym("i64"), sym("alp"), 0, 1], 0], [sym("spin-hint")]],
                        [
                            sym("let"),
                            [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("slot"), 0]], [sym("prev"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [sym("!="), sym("cur"), 0],
                                [
                                    sym("let"),
                                    [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("cur"), sym("act")],
                                        [
                                            sym("progn"),
                                            [
                                                sym("if"),
                                                [sym("=="), sym("prev"), 0],
                                                [sym("store-rel"), sym("i64"), sym("slot"), 0, sym("nxt")],
                                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("prev")], 8, sym("nxt")]
                                            ],
                                            [sym("break")]
                                        ]
                                    ],
                                    [sym("set!"), sym("prev"), sym("cur")],
                                    [sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ],
                        [sym("store-rel"), sym("i64"), sym("alp"), 0, 0],
                        [sym("while"), [sym("!="), [sym("xchg"), sym("i64"), sym("mlp"), 0, 1], 0], [sym("spin-hint")]],
                        [sym("store-rel"), sym("i64"), sym("ap"), 40, 0],
                        [sym("store-rel"), sym("i64"), sym("mlp"), 0, 0],
                        [
                            sym("let"),
                            [[sym("stash"), sym("i64"), [sym("load"), sym("i64"), sym("ap"), 24]]],
                            [sym("store"), sym("i64"), sym("ap"), 24, 0],
                            [sym("call-void"), "rt_lib_release_msgs", sym("stash")]
                        ],
                        [sym("call-void"), "rt_lib_release_msgs", [sym("xchg"), sym("i64"), sym("ap"), 16, 1]]
                    ],
                    [sym("ret")]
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
            [
                sym("if"),
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70048]], 0], 0],
                [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70048]], 0, 0],
                    [sym("call-void"), "rt_lib_err_active_add", -1]
                ]
            ],
            [
                sym("let"),
                [
                    [
                        sym("act"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 264]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("act"), 0],
                        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 40], 0]
                    ],
                    [sym("call-void"), "rt_lib_actor_detach", sym("act")]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 264]], 0, 0]
            ],
            [
                sym("let"),
                [
                    [
                        sym("cur"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70064]], 0]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70064]], 0, 0],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("let"),
                        [
                            [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                            [sym("sz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("sz"), 0],
                            [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("sz")]
                        ],
                        [sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ]
            ],
            [sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1],
            [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 1],
            [
                sym("call-void"),
                "rt_lib_free_scratch",
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69640]], 0]
            ],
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
            [[sym("argc"), sym("i64")], [sym("argv"), sym("i64")], [sym("nursery_bytes"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("nur"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", sym("nursery_bytes")]]],
                [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("nur"), 0], [sym("u>"), sym("nur"), -4096]],
                    [sym("call-void"), "rt_pal_exit", 1]
                ],
                [
                    sym("store-rel"),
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
                ],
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
                [sym("tc-store"), sym("ffi-saved-hl"), [sym("hl-get")]],
                [sym("tc-store"), sym("ffi-tramp-prev"), 1]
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
            "rt_lib_release_globals",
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
                    [sym("call-void"), "rt_lib_free_orphans_raw"],
                    [sym("call-void"), "rt_lib_free_perm_slabs"],
                    [sym("call-void"), "rt_pal_futex_table_destroy"],
                    [sym("ret")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_init_rollback",
            [[sym("itc"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret"), -1]],
                [sym("acr-lib"), [sym("tailcall"), "rt_acr_lib_init_rollback", sym("itc")]],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [[sym("src"), sym("i64"), [sym("call"), "rt_lib_stop_threads"]]],
                        [sym("if"), [sym("!="), sym("itc"), 0], [sym("call-void"), "rt_lib_tc_free", sym("itc")]],
                        [sym("if"), [sym("!="), sym("src"), 0], [sym("ret"), -3]],
                        [sym("call-void"), "rt_lib_release_globals"],
                        [sym("ret"), -1]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_do_init",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret"), -1]],
                [
                    sym("portable"),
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
                                    [sym("ret"), [sym("call"), "rt_lib_init_rollback", sym("itc")]]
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
                                    sym("sext"),
                                    sym("i64"),
                                    [
                                        sym("trunc"),
                                        sym("i32"),
                                        [
                                            sym("call-ext-raw"),
                                            "pthread_key_create",
                                            0,
                                            [sym("sym-addr"), "rt_lib_tc_key"],
                                            [sym("sym-addr"), "rt_lib_tc_destroy"]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("krc"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("call-void"),
                                    "rt_lib_set_init_err",
                                    [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2], 16]
                                ],
                                [sym("ret"), [sym("call"), "rt_lib_init_rollback", 0]]
                            ]
                        ]
                    ],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_ensure_init",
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
                        [[sym("spins"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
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
                                    [sym("=="), sym("st"), 1],
                                    [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("st"), 0],
                                    [
                                        sym("progn"),
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_owner"]],
                                            0,
                                            [sym("call-ext-raw"), "pthread_self", 0]
                                        ],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, 2],
                                        [sym("call-void"), "rt_lib_lock_release"],
                                        [
                                            sym("let"),
                                            [[sym("rc"), sym("i64"), [sym("call"), "rt_lib_do_init"]]],
                                            [sym("call-void"), "rt_lib_lock_acquire"],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_owner"]], 0, 0],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("rc"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0, 1],
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0, 1],
                                                    [
                                                        sym("store"),
                                                        sym("i8"),
                                                        [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_errbuf"]],
                                                        0,
                                                        [sym("trunc"), sym("i8"), 0]
                                                    ],
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, 1]
                                                ],
                                                [
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]],
                                                    0,
                                                    sym("rc")
                                                ]
                                            ],
                                            [sym("call-void"), "rt_lib_lock_release"],
                                            [sym("ret"), [sym("if"), [sym("=="), sym("rc"), 0], 0, -1]]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("st"), 2],
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [
                                                sym("=="),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_owner"]], 0],
                                                [sym("call-ext-raw"), "pthread_self", 0]
                                            ],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("call-void"),
                                                    "rt_lib_set_init_err",
                                                    [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_reent"]], 2], 16]
                                                ],
                                                [sym("call-void"), "rt_lib_lock_release"],
                                                [sym("ret"), -1]
                                            ]
                                        ],
                                        [sym("call-void"), "rt_lib_lock_release"],
                                        [
                                            sym("if"),
                                            [sym("<"), sym("spins"), 64],
                                            [sym("spin-hint")],
                                            [sym("call-void"), "rt_pal_sched_yield_raw"]
                                        ],
                                        [sym("set!"), sym("spins"), [sym("+"), sym("spins"), 1]],
                                        [sym("continue")]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("=="), sym("st"), -2], [sym("=="), sym("st"), 3]],
                                    [
                                        sym("call-void"),
                                        "rt_lib_set_init_err",
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_shutdown_msg"]], 2], 16]
                                    ]
                                ],
                                [sym("call-void"), "rt_lib_lock_release"],
                                [sym("ret"), -1]
                            ]
                        ],
                        [sym("ret"), -1]
                    ]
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
            [sym("tailcall"), "rt_lib_ensure_init"]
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
                    [sym("if"), [sym("!="), [sym("call"), "rt_lib_ensure_init"], 0], [sym("ret"), 0]],
                    [sym("call-void"), "rt_lib_lock_acquire"],
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0],
                            1
                        ],
                        [
                            sym("progn"),
                            [
                                sym("call-void"),
                                "rt_lib_set_init_err",
                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_stopping_msg"]], 2], 16]
                            ],
                            [sym("call-void"), "rt_lib_lock_release"],
                            [sym("ret"), 0]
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
                                [
                                    [
                                        sym("src"),
                                        sym("i64"),
                                        [
                                            sym("sext"),
                                            sym("i64"),
                                            [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_setspecific", 0, sym("key"), sym("tc")]]
                                        ]
                                    ]
                                ],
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
                            [
                                sym("or"),
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70040]], 0], 0],
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70072]], 0], 0]
                            ],
                            [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1]]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("rc"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_setspecific", 0, sym("key"), 0]]
                                    ]
                                ]
                            ],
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
            "rt_pal_sched_yield_raw",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("apple"), [sym("call-ext-raw-void"), "sched_yield", 0]],
                [sym("portable"), [sym("sys-void"), sym("sched_yield")]]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_thr_key_set",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("linux"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70072]], 0, 1],
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0],
                            1
                        ],
                        [
                            sym("call-ext-raw-void"),
                            "pthread_setspecific",
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0],
                            sym("tc")
                        ]
                    ],
                    [sym("ret")]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_thr_key_clear",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("linux"),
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
                            [sym("or"), [sym("=="), sym("st"), 1], [sym("=="), sym("st"), 3]],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("key"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")], sym("tc")],
                                    [sym("call-ext-raw-void"), "pthread_setspecific", 0, sym("key"), 0]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret")]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_stop_check",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("linux"),
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0],
                            0
                        ],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_lib_stopping_msg"]]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("apple"),
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0],
                            0
                        ],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_lib_stopping_msg"]]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("android"),
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0],
                            0
                        ],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_lib_stopping_msg"]]
                    ],
                    [sym("ret")]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_wake_actors",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("linux"),
                    [
                        sym("let"),
                        [
                            [sym("alp"), sym("i64"), [sym("sym-addr"), "rt_actor_lock"]],
                            [sym("bkts"), sym("i64"), [sym("sym-addr"), "rt_actor_buckets"]],
                            [sym("b"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0, 1], 0],
                            [sym("spin-hint")]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("b"), 1024],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("cur"),
                                        sym("i64"),
                                        [
                                            sym("load-acq"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), sym("bkts"), [sym("shl"), sym("b"), 3]]],
                                            0
                                        ]
                                    ]
                                ],
                                [
                                    sym("while"),
                                    [sym("!="), sym("cur"), 0],
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32, 2],
                                    [sym("sys-void"), sym("futex"), [sym("+"), sym("cur"), 32], 129, 2147483647, 0, 0, 0],
                                    [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                                ]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), 1]]
                        ],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0, 0]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("android"),
                    [
                        sym("let"),
                        [
                            [sym("alp"), sym("i64"), [sym("sym-addr"), "rt_actor_lock"]],
                            [sym("bkts"), sym("i64"), [sym("sym-addr"), "rt_actor_buckets"]],
                            [sym("b"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0, 1], 0],
                            [sym("spin-hint")]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("b"), 1024],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("cur"),
                                        sym("i64"),
                                        [
                                            sym("load-acq"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), sym("bkts"), [sym("shl"), sym("b"), 3]]],
                                            0
                                        ]
                                    ]
                                ],
                                [
                                    sym("while"),
                                    [sym("!="), sym("cur"), 0],
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32, 2],
                                    [sym("sys-void"), sym("futex"), [sym("+"), sym("cur"), 32], 129, 2147483647, 0, 0, 0],
                                    [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                                ]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), 1]]
                        ],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0, 0]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [
                            [sym("alp"), sym("i64"), [sym("sym-addr"), "rt_actor_lock"]],
                            [sym("bkts"), sym("i64"), [sym("sym-addr"), "rt_actor_buckets"]],
                            [sym("b"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0, 1], 0],
                            [sym("spin-hint")]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("b"), 1024],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("cur"),
                                        sym("i64"),
                                        [
                                            sym("load-acq"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), sym("bkts"), [sym("shl"), sym("b"), 3]]],
                                            0
                                        ]
                                    ]
                                ],
                                [
                                    sym("while"),
                                    [sym("!="), sym("cur"), 0],
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32, 2],
                                    [sym("call-void"), "rt_pal_futex_wake", [sym("+"), sym("cur"), 32], 2147483647],
                                    [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                                ]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), 1]]
                        ],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0, 0]
                    ],
                    [sym("ret")]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_evict_handshakes",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("linux"),
                    [
                        sym("let"),
                        [
                            [sym("slots"), sym("i64"), [sym("sym-addr"), "rt_hs_slots"]],
                            [sym("e_bit"), sym("i64"), [sym("shl"), 1, 40]],
                            [sym("i"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), 32],
                            [
                                sym("let*"),
                                [
                                    [sym("sp"), sym("i64"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3]]],
                                    [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("cur"), 0], [sym("u<"), sym("cur"), sym("e_bit")]],
                                    [
                                        sym("let-mv"),
                                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                        [
                                            sym("cas"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("sp")],
                                            0,
                                            sym("cur"),
                                            [sym("or"), sym("cur"), sym("e_bit")]
                                        ],
                                        [
                                            sym("if"),
                                            sym("ok"),
                                            [
                                                sym("progn"),
                                                [sym("sys-void"), sym("shutdown"), [sym("-"), sym("cur"), 1], 2],
                                                [
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("sp")],
                                                    0,
                                                    [sym("or"), sym("cur"), [sym("shl"), 1, 41]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("android"),
                    [
                        sym("let"),
                        [
                            [sym("slots"), sym("i64"), [sym("sym-addr"), "rt_hs_slots"]],
                            [sym("e_bit"), sym("i64"), [sym("shl"), 1, 40]],
                            [sym("i"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), 32],
                            [
                                sym("let*"),
                                [
                                    [sym("sp"), sym("i64"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3]]],
                                    [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("cur"), 0], [sym("u<"), sym("cur"), sym("e_bit")]],
                                    [
                                        sym("let-mv"),
                                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                        [
                                            sym("cas"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("sp")],
                                            0,
                                            sym("cur"),
                                            [sym("or"), sym("cur"), sym("e_bit")]
                                        ],
                                        [
                                            sym("if"),
                                            sym("ok"),
                                            [
                                                sym("progn"),
                                                [sym("sys-void"), sym("shutdown"), [sym("-"), sym("cur"), 1], 2],
                                                [
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("sp")],
                                                    0,
                                                    [sym("or"), sym("cur"), [sym("shl"), 1, 41]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [
                            [sym("slots"), sym("i64"), [sym("sym-addr"), "rt_hs_slots"]],
                            [sym("e_bit"), sym("i64"), [sym("shl"), 1, 40]],
                            [sym("i"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), 32],
                            [
                                sym("let*"),
                                [
                                    [sym("sp"), sym("i64"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3]]],
                                    [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("cur"), 0], [sym("u<"), sym("cur"), sym("e_bit")]],
                                    [
                                        sym("let-mv"),
                                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                        [
                                            sym("cas"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("sp")],
                                            0,
                                            sym("cur"),
                                            [sym("or"), sym("cur"), sym("e_bit")]
                                        ],
                                        [
                                            sym("if"),
                                            sym("ok"),
                                            [
                                                sym("progn"),
                                                [sym("sys-void"), sym("shutdown"), [sym("-"), sym("cur"), 1], 2],
                                                [
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("sp")],
                                                    0,
                                                    [sym("or"), sym("cur"), [sym("shl"), 1, 41]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [sym("ret")]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_reap_all",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("linux"),
                    [
                        sym("let"),
                        [
                            [sym("lk"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_lock"]]],
                            [sym("hd"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_head"]]]
                        ],
                        [sym("while"), [sym("!="), [sym("xchg"), sym("i64"), sym("lk"), 0, 1], 0], [sym("spin-hint")]],
                        [
                            sym("let"),
                            [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("hd"), 0]]],
                            [sym("store"), sym("i64"), sym("hd"), 0, 0],
                            [sym("store-rel"), sym("i64"), sym("lk"), 0, 0],
                            [
                                sym("while"),
                                [sym("!="), sym("cur"), 0],
                                [
                                    sym("let"),
                                    [
                                        [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32]],
                                        [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                        [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]],
                                        [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16]],
                                        [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]
                                    ],
                                    [sym("call-void"), "rt_pal_thread_join", sym("h")],
                                    [sym("if"), [sym("!="), sym("tc"), 0], [sym("call-void"), "rt_lib_tc_free", sym("tc")]],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("sb"), 0], [sym(">"), sym("ssz"), 0]],
                                        [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), sym("ssz")]
                                    ],
                                    [sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [
                            [sym("lk"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_lock"]]],
                            [sym("hd"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_head"]]]
                        ],
                        [sym("while"), [sym("!="), [sym("xchg"), sym("i64"), sym("lk"), 0, 1], 0], [sym("spin-hint")]],
                        [
                            sym("let"),
                            [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("hd"), 0]]],
                            [sym("store"), sym("i64"), sym("hd"), 0, 0],
                            [sym("store-rel"), sym("i64"), sym("lk"), 0, 0],
                            [
                                sym("while"),
                                [sym("!="), sym("cur"), 0],
                                [
                                    sym("let"),
                                    [
                                        [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32]],
                                        [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                        [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]],
                                        [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16]],
                                        [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]
                                    ],
                                    [sym("call-void"), "rt_pal_thread_join", sym("h")],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym(">="), sym("h"), 0], [sym("!="), sym("tc"), 0]],
                                        [
                                            sym("while"),
                                            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 192]], 0], 0],
                                            [sym("call-void"), "rt_pal_sched_yield_raw"]
                                        ]
                                    ],
                                    [sym("if"), [sym("!="), sym("tc"), 0], [sym("call-void"), "rt_lib_tc_free", sym("tc")]],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("sb"), 0], [sym(">"), sym("ssz"), 0]],
                                        [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), sym("ssz")]
                                    ],
                                    [sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("android"),
                    [
                        sym("let"),
                        [
                            [sym("lk"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_lock"]]],
                            [sym("hd"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_head"]]]
                        ],
                        [sym("while"), [sym("!="), [sym("xchg"), sym("i64"), sym("lk"), 0, 1], 0], [sym("spin-hint")]],
                        [
                            sym("let"),
                            [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("hd"), 0]]],
                            [sym("store"), sym("i64"), sym("hd"), 0, 0],
                            [sym("store-rel"), sym("i64"), sym("lk"), 0, 0],
                            [
                                sym("while"),
                                [sym("!="), sym("cur"), 0],
                                [
                                    sym("let"),
                                    [
                                        [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32]],
                                        [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                        [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]],
                                        [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16]],
                                        [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]
                                    ],
                                    [sym("call-void"), "rt_pal_thread_join", sym("h")],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym(">="), sym("h"), 0], [sym("!="), sym("tc"), 0]],
                                        [
                                            sym("while"),
                                            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 192]], 0], 0],
                                            [sym("call-void"), "rt_pal_sched_yield_raw"]
                                        ]
                                    ],
                                    [sym("if"), [sym("!="), sym("tc"), 0], [sym("call-void"), "rt_lib_tc_free", sym("tc")]],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("sb"), 0], [sym(">"), sym("ssz"), 0]],
                                        [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), sym("ssz")]
                                    ],
                                    [sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret")]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_free_msg_slabs",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let"),
                [
                    [sym("hd"), sym("i64"), [sym("sym-addr"), "rt_msg_slab_head"]],
                    [sym("nsz"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1], 16384, 4096]],
                    [sym("cur"), sym("i64"), 0]
                ],
                [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_msg_slab_cnt"]], 0, 0],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("let"),
                        [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                        [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("nsz")],
                        [sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_free_xf_blks",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let"),
                [[sym("cls"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("cls"), 5],
                    [
                        sym("let*"),
                        [
                            [
                                sym("hd"),
                                sym("i64"),
                                [sym("+"), [sym("sym-addr"), "rt_xf_blk_head"], [sym("shl"), sym("cls"), 3]]
                            ],
                            [sym("bytes"), sym("i64"), [sym("shl"), 65536, [sym("shl"), sym("cls"), 1]]],
                            [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0, 0],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_xf_blk_cnt"], [sym("shl"), sym("cls"), 3]]],
                            0,
                            0
                        ],
                        [
                            sym("while"),
                            [sym("!="), sym("cur"), 0],
                            [
                                sym("let"),
                                [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                                [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("bytes")],
                                [sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("cls"), [sym("+"), sym("cls"), 1]]
                ],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_stop_pool",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("linux"),
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0],
                            0
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("nw"),
                                    sym("i64"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0]
                                ],
                                [sym("tab"), sym("i64"), [sym("sym-addr"), "rt_lib_pool_thr"]],
                                [sym("i"), sym("i64"), 0]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0, 1],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0, 1],
                            [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_wake_seq"], 129, 2147483647, 0, 0, 0],
                            [sym("if"), [sym(">"), sym("nw"), 8], [sym("set!"), sym("nw"), 8]],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("nw")],
                                [
                                    sym("let*"),
                                    [
                                        [sym("ep"), sym("i64"), [sym("+"), sym("tab"), [sym("shl"), sym("i"), 4]]],
                                        [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0]],
                                        [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("h"), 0],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_pal_thread_join", sym("h")],
                                            [sym("call-void"), "rt_lib_tc_free", sym("tc")],
                                            [sym("call-void"), "rt_pal_munmap_raw", [sym("-"), sym("tc"), 2097152], 2097152]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0, 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8, 0]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0, 0],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0, 0],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0, 0]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("sc"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0]
                            ]
                        ],
                        [sym("call-void"), "rt_lib_free_scratch", sym("sc")],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0, 0]
                    ],
                    [sym("call-void"), "rt_lib_free_msg_slabs"],
                    [sym("call-void"), "rt_lib_free_xf_blks"],
                    [sym("ret")]
                ],
                [
                    sym("apple"),
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0],
                            0
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("nw"),
                                    sym("i64"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0]
                                ],
                                [sym("tab"), sym("i64"), [sym("sym-addr"), "rt_lib_pool_thr"]],
                                [sym("i"), sym("i64"), 0]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0, 1],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0, 1],
                            [sym("call-void"), "rt_pal_futex_wake", [sym("sym-addr"), "rt_pool_wake_seq"], 2147483647],
                            [sym("if"), [sym(">"), sym("nw"), 8], [sym("set!"), sym("nw"), 8]],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("nw")],
                                [
                                    sym("let*"),
                                    [
                                        [sym("ep"), sym("i64"), [sym("+"), sym("tab"), [sym("shl"), sym("i"), 4]]],
                                        [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0]],
                                        [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("h"), 0],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_pal_thread_join", sym("h")],
                                            [sym("call-void"), "rt_lib_tc_free", sym("tc")],
                                            [sym("call-void"), "rt_pal_munmap_raw", [sym("-"), sym("tc"), 2097152], 2097152]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0, 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8, 0]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0, 0],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0, 0],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0, 0]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("sc"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0]
                            ]
                        ],
                        [sym("call-void"), "rt_lib_free_scratch", sym("sc")],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0, 0]
                    ],
                    [sym("call-void"), "rt_lib_free_msg_slabs"],
                    [sym("call-void"), "rt_lib_free_xf_blks"],
                    [sym("ret")]
                ],
                [
                    sym("android"),
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0],
                            0
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("nw"),
                                    sym("i64"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0]
                                ],
                                [sym("tab"), sym("i64"), [sym("sym-addr"), "rt_lib_pool_thr"]],
                                [sym("i"), sym("i64"), 0]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0, 1],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0, 1],
                            [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_wake_seq"], 129, 2147483647, 0, 0, 0],
                            [sym("if"), [sym(">"), sym("nw"), 8], [sym("set!"), sym("nw"), 8]],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("nw")],
                                [
                                    sym("let*"),
                                    [
                                        [sym("ep"), sym("i64"), [sym("+"), sym("tab"), [sym("shl"), sym("i"), 4]]],
                                        [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0]],
                                        [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("h"), 0],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_pal_thread_join", sym("h")],
                                            [sym("call-void"), "rt_lib_tc_free", sym("tc")],
                                            [sym("call-void"), "rt_pal_munmap_raw", [sym("-"), sym("tc"), 2097152], 2097152]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0, 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8, 0]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0, 0],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0, 0],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0, 0]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("sc"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0]
                            ]
                        ],
                        [sym("call-void"), "rt_lib_free_scratch", sym("sc")],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0, 0]
                    ],
                    [sym("call-void"), "rt_lib_free_msg_slabs"],
                    [sym("call-void"), "rt_lib_free_xf_blks"],
                    [sym("ret")]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_stop_threads",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret"), 0]],
                [
                    sym("linux"),
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0, 1],
                    [sym("call-void"), "rt_lib_wake_actors"],
                    [
                        sym("let"),
                        [
                            [
                                sym("lfd"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        [sym("if"), [sym(">="), sym("lfd"), 0], [sym("sys-void"), sym("shutdown"), sym("lfd"), 2]]
                    ],
                    [sym("call-void"), "rt_lib_evict_handshakes"],
                    [
                        sym("let"),
                        [[sym("waited"), sym("i64"), 0], [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8, 1000000],
                        [
                            sym("while"),
                            [
                                sym("!="),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0],
                                0
                            ],
                            [
                                sym("if"),
                                [sym(">="), sym("waited"), 5000],
                                [
                                    sym("progn"),
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0, 0],
                                    [sym("ret"), -1]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("waited"), 63], 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_lib_wake_actors"],
                                    [sym("call-void"), "rt_lib_evict_handshakes"]
                                ]
                            ],
                            [sym("sys-void"), sym("nanosleep"), sym("ts"), 0],
                            [sym("set!"), sym("waited"), [sym("+"), sym("waited"), 1]]
                        ]
                    ],
                    [sym("call-void"), "rt_lib_reap_all"],
                    [
                        sym("let"),
                        [
                            [
                                sym("lfd2"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("lfd2"), 0],
                            [
                                sym("progn"),
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0, -1],
                                [sym("sys-void"), sym("close"), sym("lfd2")]
                            ]
                        ]
                    ],
                    [sym("call-void"), "rt_lib_stop_pool"],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0, 0],
                    [sym("ret"), 0]
                ],
                [
                    sym("apple"),
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0, 1],
                    [sym("call-void"), "rt_lib_wake_actors"],
                    [
                        sym("let"),
                        [
                            [
                                sym("lfd"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        [sym("if"), [sym(">="), sym("lfd"), 0], [sym("sys-void"), sym("shutdown"), sym("lfd"), 2]]
                    ],
                    [sym("call-void"), "rt_lib_evict_handshakes"],
                    [
                        sym("let"),
                        [[sym("waited"), sym("i64"), 0], [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8, 1000000],
                        [
                            sym("while"),
                            [
                                sym("!="),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0],
                                0
                            ],
                            [
                                sym("if"),
                                [sym(">="), sym("waited"), 5000],
                                [
                                    sym("progn"),
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0, 0],
                                    [sym("ret"), -1]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("waited"), 63], 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_lib_wake_actors"],
                                    [sym("call-void"), "rt_lib_evict_handshakes"]
                                ]
                            ],
                            [sym("sys-void"), sym("nanosleep"), sym("ts"), 0],
                            [sym("set!"), sym("waited"), [sym("+"), sym("waited"), 1]]
                        ]
                    ],
                    [sym("call-void"), "rt_lib_reap_all"],
                    [
                        sym("let"),
                        [
                            [
                                sym("lfd2"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("lfd2"), 0],
                            [
                                sym("progn"),
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0, -1],
                                [sym("sys-void"), sym("close"), sym("lfd2")]
                            ]
                        ]
                    ],
                    [sym("call-void"), "rt_lib_stop_pool"],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0, 0],
                    [sym("ret"), 0]
                ],
                [
                    sym("android"),
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0, 1],
                    [sym("call-void"), "rt_lib_wake_actors"],
                    [
                        sym("let"),
                        [
                            [
                                sym("lfd"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        [sym("if"), [sym(">="), sym("lfd"), 0], [sym("sys-void"), sym("shutdown"), sym("lfd"), 2]]
                    ],
                    [sym("call-void"), "rt_lib_evict_handshakes"],
                    [
                        sym("let"),
                        [[sym("waited"), sym("i64"), 0], [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8, 1000000],
                        [
                            sym("while"),
                            [
                                sym("!="),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0],
                                0
                            ],
                            [
                                sym("if"),
                                [sym(">="), sym("waited"), 5000],
                                [
                                    sym("progn"),
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0, 0],
                                    [sym("ret"), -1]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("waited"), 63], 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_lib_wake_actors"],
                                    [sym("call-void"), "rt_lib_evict_handshakes"]
                                ]
                            ],
                            [sym("sys-void"), sym("nanosleep"), sym("ts"), 0],
                            [sym("set!"), sym("waited"), [sym("+"), sym("waited"), 1]]
                        ]
                    ],
                    [sym("call-void"), "rt_lib_reap_all"],
                    [
                        sym("let"),
                        [
                            [
                                sym("lfd2"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("lfd2"), 0],
                            [
                                sym("progn"),
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0, -1],
                                [sym("sys-void"), sym("close"), sym("lfd2")]
                            ]
                        ]
                    ],
                    [sym("call-void"), "rt_lib_stop_pool"],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0, 0],
                    [sym("ret"), 0]
                ],
                [sym("portable"), [sym("ret"), 0]]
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
                            [sym("=="), sym("st"), 0],
                            [
                                sym("progn"),
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, -2],
                                [sym("call-void"), "rt_lib_lock_release"],
                                [sym("ret"), 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("st"), -1],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [
                                            sym("!="),
                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0],
                                            0
                                        ],
                                        [
                                            sym("!="),
                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0],
                                            0
                                        ]
                                    ],
                                    [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1]]
                                ],
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, -2],
                                [sym("call-void"), "rt_lib_lock_release"],
                                [sym("ret"), 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("st"), -3],
                            [
                                sym("progn"),
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, 4],
                                [sym("call-void"), "rt_lib_lock_release"],
                                [
                                    sym("let"),
                                    [[sym("frc"), sym("i64"), [sym("call"), "rt_lib_stop_threads"]]],
                                    [sym("call-void"), "rt_lib_lock_acquire"],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("frc"), 0],
                                        [
                                            sym("progn"),
                                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, -3],
                                            [sym("call-void"), "rt_lib_lock_release"],
                                            [sym("ret"), -1]
                                        ]
                                    ],
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, -2],
                                    [sym("call-void"), "rt_lib_release_globals"],
                                    [sym("call-void"), "rt_lib_lock_release"],
                                    [sym("ret"), 0]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("st"), 1],
                            [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1]]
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
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, 3],
                        [sym("call-void"), "rt_lib_lock_release"]
                    ],
                    [
                        sym("let"),
                        [[sym("src"), sym("i64"), [sym("call"), "rt_lib_stop_threads"]]],
                        [sym("call-void"), "rt_lib_lock_acquire"],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("!="), sym("src"), 0],
                                [
                                    sym("!="),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]], 0],
                                    0
                                ]
                            ],
                            [
                                sym("progn"),
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, 1],
                                [sym("call-void"), "rt_lib_lock_release"],
                                [sym("ret"), -1]
                            ]
                        ]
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
                    [sym("call-void"), "rt_lib_release_globals"],
                    [sym("call-void"), "rt_lib_lock_release"],
                    [sym("ret"), 0]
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

# Return the Apple AArch64 machine-level pthread start routine rt_pal_pthread_trampoline (C ABI, x0 = start
# packet) as AArch64 ASM IR: saves x19..x30, unpacks the packet through rt_pal_pthread_trampoline_prep, sets
# x28 = tc, x27 = [tc+16] (hp), x26 = [tc+24] (hl), x19..x22 = nil and a hard-terminated counted frame
# ([x29] = 0, [x29-8] = 0 slots), calls entry(arg), clears the --lib TLS binding, then publishes [tc+192] = 1
# (store-release, last: a reaper or shutdown that sees it may free the TC and delete rt_lib_tc_key) and returns NULL.
# Appended to Apple and Android objects only (never writes TPIDR_EL0, so Bionic's thread pointer stays intact).
def xa_air_rt_pal_a64_pthread_tramp_ir():
    return [
        [sym("lbl"), "rt_pal_pthread_trampoline"],
        [sym("stp-pre"), 29, 30, 31, -2],
        [sym("mov-rr"), 29, 31],
        [sym("stp-pre"), 19, 20, 31, -2],
        [sym("stp-pre"), 21, 22, 31, -2],
        [sym("stp-pre"), 23, 24, 31, -2],
        [sym("stp-pre"), 25, 26, 31, -2],
        [sym("stp-pre"), 27, 28, 31, -2],
        [sym("sub-i"), 31, 31, 48],
        [sym("add-i"), 1, 31, 0],
        [sym("bl"), "rt_pal_pthread_trampoline_prep"],
        [sym("ldr-x"), 9, 31, 0],
        [sym("ldr-x"), 0, 31, 8],
        [sym("ldr-x"), 28, 31, 16],
        [sym("str-x"), 28, 28, 0],
        [sym("ldr-x"), 27, 28, 16],
        [sym("ldr-x"), 26, 28, 24],
        [sym("movz"), 19, 7, 0],
        [sym("movz"), 20, 7, 0],
        [sym("movz"), 21, 7, 0],
        [sym("movz"), 22, 7, 0],
        [sym("add-i"), 29, 31, 40],
        [sym("str-x"), 31, 29, 0],
        [sym("stur-x"), 31, 29, -8],
        [sym("blr"), 9],
        [sym("ldr-x"), 0, 31, 24],
        [sym("bl"), "rt_pal_pthread_trampoline_fini"],
        [sym("ldr-x"), 16, 31, 16],
        [sym("add-i"), 16, 16, 192],
        [sym("movz"), 17, 1, 0],
        [sym("stlr-x"), 17, 16],
        [sym("add-i"), 31, 31, 48],
        [sym("ldp-post"), 27, 28, 31, 2],
        [sym("ldp-post"), 25, 26, 31, 2],
        [sym("ldp-post"), 23, 24, 31, 2],
        [sym("ldp-post"), 21, 22, 31, 2],
        [sym("ldp-post"), 19, 20, 31, 2],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("movz"), 0, 0, 0],
        [sym("ret")]
    ]

# Return the x86-64 Android (tc-r15) machine-level pthread start routine rt_pal_pthread_trampoline (SysV C ABI, rdi =
# start packet) as x86-64 IR: saves rbx/rbp/r12..r15, unpacks the packet through rt_pal_pthread_trampoline_prep,
# sets r15 = tc ([tc] = tc), r12 = [tc+16] (hp), r13 = [tc+24] (hl), rbx/r14 = nil and a terminated counted frame
# ([rbp] = 0, [rbp-8] = 0 slots), calls entry(arg), clears the --lib TLS binding, then publishes [tc+192] = 1
# (a plain x86-64 store is a release store; last, since a reaper or shutdown that sees it may free the TC and delete
# rt_lib_tc_key), restores the callee-saved registers and returns NULL. Never touches %gs, FSGSBASE or arch_prctl (Bionic owns the thread's TLS).
def xa_air_rt_pal_x64_pthread_tramp_ir():
    return [
        [0, "rt_pal_pthread_trampoline"],
        [18, 3],
        [18, 5],
        [18, 12],
        [18, 13],
        [18, 14],
        [18, 15],
        [12, 4, 40],
        [1, 6, 4],
        [9, "rt_pal_pthread_trampoline_prep"],
        [2, 15, 4, 16],
        [3, 15, 0, 15],
        [2, 12, 15, 16],
        [2, 13, 15, 24],
        [4, 3, 7],
        [4, 14, 7],
        [2, 0, 4, 0],
        [2, 7, 4, 8],
        [20, 0],
        [1, 5, 4],
        [20, 0],
        [59, 0],
        [11, 4, 16],
        [2, 7, 4, 24],
        [9, "rt_pal_pthread_trampoline_fini"],
        [2, 10, 4, 16],
        [4, 11, 1],
        [3, 10, 192, 11],
        [11, 4, 40],
        [19, 15],
        [19, 14],
        [19, 13],
        [19, 12],
        [19, 5],
        [19, 3],
        [163, 0, 0],
        [21]
    ]

# Drop the fail-closed AIR rt_pal_pthread_trampoline from a lowered runtime function list, for object writers
# that append the machine-level trampoline (xa-air-rt-pal-a64-pthread-tramp-ir, xa-air-rt-pal-x64-pthread-tramp-ir)
# under the same label.
def xa_air_rt_pal_drop_fallback_tramp(fns, acc):
    if (fns is None):
        return reverse(acc)
    elif al_equal(xa_air_fn_name(head(fns)), "rt_pal_pthread_trampoline"):
        return xa_air_rt_pal_drop_fallback_tramp(tail(fns), acc)
    else:
        return xa_air_rt_pal_drop_fallback_tramp(tail(fns), cons(head(fns), acc))

# Zero-copy FFI scan, span-eq & short-span memcpy routines (tier-1 sandbox=2 gated, bounds/wrap checked).
def xa_air_rt_pal_ffi_scan_routines():
    return [
        [
            sym("routine"),
            "rt_ffi_memcpy_raw",
            [[sym("d"), sym("i64")], [sym("s"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("u>"), sym("n"), 32],
                [
                    sym("progn"),
                    [sym("memcpy"), [sym("i64->ptr"), sym("d")], [sym("i64->ptr"), sym("s")], sym("n")],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3]]]
                ]
            ],
            [sym("if"), [sym("<="), sym("n"), 0], [sym("ret"), [sym("fix-word"), 0]]],
            [
                sym("let"),
                [
                    [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("d")]],
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("s")]]
                ],
                [
                    sym("if"),
                    [sym("u<="), sym("n"), 8],
                    [
                        sym("progn"),
                        [
                            sym("if"),
                            [sym("=="), sym("n"), 1],
                            [
                                sym("progn"),
                                [sym("store"), sym("i8"), sym("dp"), 0, [sym("load"), sym("i8"), sym("sp"), 0]],
                                [sym("ret"), [sym("fix-word"), 8]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("n"), 2],
                            [
                                sym("progn"),
                                [sym("store"), sym("i16"), sym("dp"), 0, [sym("load"), sym("i16"), sym("sp"), 0]],
                                [sym("ret"), [sym("fix-word"), 16]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("n"), 3],
                            [
                                sym("let"),
                                [
                                    [sym("h"), sym("i16"), [sym("load"), sym("i16"), sym("sp"), 0]],
                                    [sym("b"), sym("i8"), [sym("load"), sym("i8"), sym("sp"), 2]]
                                ],
                                [sym("store"), sym("i16"), sym("dp"), 0, sym("h")],
                                [sym("store"), sym("i8"), sym("dp"), 2, sym("b")],
                                [sym("ret"), [sym("fix-word"), 24]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("n"), 4],
                            [
                                sym("progn"),
                                [sym("store"), sym("i32"), sym("dp"), 0, [sym("load"), sym("i32"), sym("sp"), 0]],
                                [sym("ret"), [sym("fix-word"), 32]]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("a0"), sym("i32"), [sym("load"), sym("i32"), sym("sp"), 0]],
                                [sym("a1"), sym("i32"), [sym("load"), sym("i32"), sym("sp"), [sym("-"), sym("n"), 4]]]
                            ],
                            [sym("store"), sym("i32"), sym("dp"), 0, sym("a0")],
                            [sym("store"), sym("i32"), sym("dp"), [sym("-"), sym("n"), 4], sym("a1")],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3]]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u<="), sym("n"), 16],
                    [
                        sym("let"),
                        [
                            [sym("b0"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 0]],
                            [sym("b1"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), [sym("-"), sym("n"), 8]]]
                        ],
                        [sym("store"), sym("i64"), sym("dp"), 0, sym("b0")],
                        [sym("store"), sym("i64"), sym("dp"), [sym("-"), sym("n"), 8], sym("b1")],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3]]]
                    ]
                ],
                [
                    sym("impl"),
                    [
                        sym("x86-64"),
                        [
                            sym("let"),
                            [
                                [sym("v0"), [sym("vec"), sym("i8"), 16], [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), 0]],
                                [
                                    sym("v1"),
                                    [sym("vec"), sym("i8"), 16],
                                    [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), [sym("-"), sym("n"), 16]]
                                ]
                            ],
                            [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("dp"), 0, sym("v0")],
                            [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("dp"), [sym("-"), sym("n"), 16], sym("v1")],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3]]]
                        ]
                    ],
                    [
                        sym("aarch64"),
                        [
                            sym("let"),
                            [
                                [sym("v0"), [sym("vec"), sym("i8"), 16], [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), 0]],
                                [
                                    sym("v1"),
                                    [sym("vec"), sym("i8"), 16],
                                    [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), [sym("-"), sym("n"), 16]]
                                ]
                            ],
                            [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("dp"), 0, sym("v0")],
                            [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("dp"), [sym("-"), sym("n"), 16], sym("v1")],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3]]]
                        ]
                    ],
                    [
                        sym("portable"),
                        [
                            sym("let"),
                            [
                                [sym("q0"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 0]],
                                [sym("q1"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 8]],
                                [sym("q2"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), [sym("-"), sym("n"), 16]]],
                                [sym("q3"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), [sym("-"), sym("n"), 8]]]
                            ],
                            [sym("store"), sym("i64"), sym("dp"), 0, sym("q0")],
                            [sym("store"), sym("i64"), sym("dp"), 8, sym("q1")],
                            [sym("store"), sym("i64"), sym("dp"), [sym("-"), sym("n"), 16], sym("q2")],
                            [sym("store"), sym("i64"), sym("dp"), [sym("-"), sym("n"), 8], sym("q3")],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_find_json_special",
            [[sym("pv"), sym("val")], [sym("sv"), sym("val")], [sym("ev"), sym("val")]],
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
                [
                    [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("sv")]],
                    [sym("we"), sym("i64"), [sym("val->i64"), sym("ev")]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("and"), [sym("or"), [sym("or"), sym("wp"), sym("ws")], sym("we")], 7], 0],
                        [sym(">"), sym("wp"), 0],
                        [sym(">="), sym("ws"), 0],
                        [sym(">="), sym("we"), sym("ws")]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("p"), sym("i64"), [sym("shr"), sym("wp"), 3]],
                            [sym("lo"), sym("i64"), [sym("shr"), sym("ws"), 3]],
                            [sym("hi"), sym("i64"), [sym("shr"), sym("we"), 3]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("u<="), sym("hi"), 268435456],
                                [sym("u>="), [sym("+"), sym("p"), sym("hi")], sym("p")]
                            ],
                            [sym("tailcall"), "rt_w1d_json_special", sym("p"), sym("lo"), sym("hi")]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    [sym("lo"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("sv")]],
                    [sym("hi"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("ev")]]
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
                    [
                        sym("or"),
                        [sym("or"), [sym("<"), sym("lo"), 0], [sym("<"), sym("hi"), sym("lo")]],
                        [sym("u>"), sym("hi"), 268435456]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [sym("if"), [sym(">"), sym("hi"), 0], [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("hi")]],
                [sym("tailcall"), "rt_w1d_json_special", sym("p"), sym("lo"), sym("hi")]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_skip_json_ws",
            [[sym("pv"), sym("val")], [sym("sv"), sym("val")], [sym("ev"), sym("val")]],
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
                [
                    [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("sv")]],
                    [sym("we"), sym("i64"), [sym("val->i64"), sym("ev")]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("and"), [sym("or"), [sym("or"), sym("wp"), sym("ws")], sym("we")], 7], 0],
                        [sym(">"), sym("wp"), 0],
                        [sym(">="), sym("ws"), 0],
                        [sym(">="), sym("we"), sym("ws")]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("p"), sym("i64"), [sym("shr"), sym("wp"), 3]],
                            [sym("lo"), sym("i64"), [sym("shr"), sym("ws"), 3]],
                            [sym("hi"), sym("i64"), [sym("shr"), sym("we"), 3]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("u<="), sym("hi"), 268435456],
                                [sym("u>="), [sym("+"), sym("p"), sym("hi")], sym("p")]
                            ],
                            [sym("tailcall"), "rt_w1d_skip_ws_rest", sym("p"), sym("lo"), sym("hi")]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    [sym("lo"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("sv")]],
                    [sym("hi"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("ev")]]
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
                    [
                        sym("or"),
                        [sym("or"), [sym("<"), sym("lo"), 0], [sym("<"), sym("hi"), sym("lo")]],
                        [sym("u>"), sym("hi"), 268435456]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [sym("if"), [sym(">"), sym("hi"), 0], [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("hi")]],
                [sym("tailcall"), "rt_w1d_skip_ws_rest", sym("p"), sym("lo"), sym("hi")]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_span_eq",
            [[sym("pv"), sym("val")], [sym("offv"), sym("val")], [sym("litv"), sym("val")]],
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
                [[sym("wl"), sym("i64"), [sym("val->i64"), sym("litv")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wl"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
                        [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]],
                        [sym("lobj"), sym("i64"), [sym("-"), sym("wl"), 2]],
                        [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("lobj")], 8]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), [sym("and"), [sym("or"), sym("wp"), sym("wo")], 7], 0],
                            [sym(">"), sym("wp"), 0],
                            [sym(">="), sym("wo"), 0],
                            [sym("u<="), sym("n"), 268435456]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("p"), sym("i64"), [sym("shr"), sym("wp"), 3]],
                                [sym("off"), sym("i64"), [sym("shr"), sym("wo"), 3]],
                                [sym("addr"), sym("i64"), [sym("+"), sym("p"), sym("off")]]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("u>="), sym("addr"), sym("p")],
                                    [sym("u>="), [sym("+"), sym("addr"), sym("n")], sym("addr")]
                                ],
                                [
                                    sym("tailcall"),
                                    "rt_w1d_eq_bytes_val",
                                    sym("addr"),
                                    sym("n"),
                                    [sym("+"), sym("lobj"), 16],
                                    sym("n")
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                            [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]]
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
                            [sym("or"), [sym("<"), sym("off"), 0], [sym("u>"), sym("n"), 268435456]],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]],
                            [sym("if"), [sym(">"), sym("n"), 0], [sym("call"), "rt_ffi_ptr_add_raw", sym("addr"), sym("n")]],
                            [
                                sym("tailcall"),
                                "rt_w1d_eq_bytes_val",
                                sym("addr"),
                                sym("n"),
                                [sym("+"), sym("lobj"), 16],
                                sym("n")
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_copy_at",
            [
                [sym("dpv"), sym("val")],
                [sym("dov"), sym("val")],
                [sym("spv"), sym("val")],
                [sym("sov"), sym("val")],
                [sym("nv"), sym("val")]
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
                sym("let"),
                [
                    [sym("wdp"), sym("i64"), [sym("val->i64"), sym("dpv")]],
                    [sym("wdo"), sym("i64"), [sym("val->i64"), sym("dov")]],
                    [sym("wsp"), sym("i64"), [sym("val->i64"), sym("spv")]],
                    [sym("wso"), sym("i64"), [sym("val->i64"), sym("sov")]],
                    [sym("wn"), sym("i64"), [sym("val->i64"), sym("nv")]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [
                            sym("=="),
                            [
                                sym("and"),
                                [
                                    sym("or"),
                                    [sym("or"), [sym("or"), sym("wdp"), sym("wdo")], [sym("or"), sym("wsp"), sym("wso")]],
                                    sym("wn")
                                ],
                                7
                            ],
                            0
                        ],
                        [sym(">"), sym("wdp"), 0],
                        [sym(">"), sym("wsp"), 0],
                        [sym(">="), sym("wn"), 0]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("dp"), sym("i64"), [sym("shr"), sym("wdp"), 3]],
                            [sym("doff"), sym("i64"), [sym("sar"), sym("wdo"), 3]],
                            [sym("sp"), sym("i64"), [sym("shr"), sym("wsp"), 3]],
                            [sym("soff"), sym("i64"), [sym("sar"), sym("wso"), 3]],
                            [sym("n"), sym("i64"), [sym("shr"), sym("wn"), 3]],
                            [sym("d"), sym("i64"), [sym("+"), sym("dp"), sym("doff")]],
                            [sym("s"), sym("i64"), [sym("+"), sym("sp"), sym("soff")]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("u<="), sym("n"), 268435456],
                                [sym(">"), sym("d"), 0],
                                [sym(">"), sym("s"), 0],
                                [
                                    sym("if"),
                                    [sym(">="), sym("doff"), 0],
                                    [sym("u>="), sym("d"), sym("dp")],
                                    [sym("u<"), sym("d"), sym("dp")]
                                ],
                                [
                                    sym("if"),
                                    [sym(">="), sym("soff"), 0],
                                    [sym("u>="), sym("s"), sym("sp")],
                                    [sym("u<"), sym("s"), sym("sp")]
                                ],
                                [sym("u>="), [sym("+"), sym("d"), sym("n")], sym("d")],
                                [sym("u>="), [sym("+"), sym("s"), sym("n")], sym("s")]
                            ],
                            [sym("tailcall"), "rt_ffi_memcpy_raw", sym("d"), sym("s"), sym("n")]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("dp"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("dpv")]],
                    [sym("doff"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("dov")]],
                    [sym("sp"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("spv")]],
                    [sym("soff"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("sov")]],
                    [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("dp"), 0], [sym("=="), sym("sp"), 0]],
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
                    sym("let"),
                    [
                        [sym("d"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("dp"), sym("doff")]],
                        [sym("s"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("sp"), sym("soff")]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("d"), 0], [sym("=="), sym("s"), 0]],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym(">"), sym("n"), 0],
                        [
                            sym("progn"),
                            [sym("call"), "rt_ffi_ptr_add_raw", sym("d"), sym("n")],
                            [sym("call"), "rt_ffi_ptr_add_raw", sym("s"), sym("n")]
                        ]
                    ],
                    [sym("tailcall"), "rt_ffi_memcpy_raw", sym("d"), sym("s"), sym("n")]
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
        xa_air_rt_pal_ffi_scan_routines(),
        xa_air_rt_pal_lib_routines()
    ])

