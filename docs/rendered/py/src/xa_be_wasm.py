# [Alien pure view (python) | 316 fns, 0 structs | 0 effectful]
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
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Thread-context base address (TC slots of docs/AIR.md Appendix B, 128 KiB).
def xa_be_wasm_tc_base():
    return 4096

# Lowest address of the shadow root stack (1 MiB, grows down from xa-be-wasm-shadow-hi).
def xa_be_wasm_shadow_lo():
    return 135168

# One-past-highest shadow stack address (initial $ssp).
def xa_be_wasm_shadow_hi():
    return 1183744

# Output capture buffer used by wasm32-unknown-unknown writes (1 MiB).
def xa_be_wasm_outbuf():
    return 1183744

# Output capture buffer capacity in bytes.
def xa_be_wasm_outbuf_cap():
    return 1048576

# NUL-terminated last-error buffer returned by `alien_last_error` (4 KiB).
def xa_be_wasm_lasterr():
    return 2232320

# Scratch cells for capture length, exit code, WASI ciovec, errno scratch and the clock result.
def xa_be_wasm_scratch():
    return 2236416

# Base address of the static data image (runtime + user data).
def xa_be_wasm_data_base():
    return 2240512

# Initial extent of the non-moving host FFI exchange arena, placed right after static data.
def xa_be_wasm_ffi_size():
    return 4194304

# Maximum linear memory pages (256 MiB ceiling).
def xa_be_wasm_max_pages():
    return 4096

# Global index of the heap pointer ($hp).
def xa_be_wasm_g_hp():
    return 0

# Global index of the heap limit ($hl).
def xa_be_wasm_g_hl():
    return 1

# Global index of the current shadow frame pointer ($fp, 0 = none).
def xa_be_wasm_g_fp():
    return 2

# Global index of the shadow stack pointer ($ssp, lowest used byte).
def xa_be_wasm_g_ssp():
    return 3

# Global index of the current closure ($clo, read by l.clo.self).
def xa_be_wasm_g_clo():
    return 4

# Global index of the dynamic result count ($mvn, i32).
def xa_be_wasm_g_mvn():
    return 5

# Global index of extra result register k (1..7).
def xa_be_wasm_g_mv(k):
    return al_wrap((5 + k))

# Global index of the memory limit minus the 4 KiB guard ($memlim4k, i64).
def xa_be_wasm_g_memlim():
    return 13

# Global index of the runtime-initialized flag ($inited, i32).
def xa_be_wasm_g_inited():
    return 14

# Global index of the FFI arena bump pointer ($ffibrk, i64).
def xa_be_wasm_g_ffibrk():
    return 15

# Global index of the FFI arena end ($ffiend, i64).
def xa_be_wasm_g_ffiend():
    return 16

# Global index of the allocation stress flag (i32, off by default).
def xa_be_wasm_g_gc_stress():
    return 17

# Global index of the number of collections requested by the stress flag.
def xa_be_wasm_g_gc_stress_count():
    return 18

# Global index of the in-wasm flag ($act, i32): set while an export-c wrapper or the entry point runs wasm code and
# cleared around host import calls, so a host entry that still finds it set knows an uncatchable trap killed the
# previous activation.
def xa_be_wasm_g_act():
    return 19

# Global index of the innermost suspended host import record ($imp_rec, i64 shadow-stack address, 0 = none).
def xa_be_wasm_g_imp_rec():
    return 20

# Lowest shadow-stack address ordinary functions may allocate down to; the 64 KiB red zone below it is reserved for
# noguard runtime routines (the fatal-error path) so reporting an overflow never needs more stack.
def xa_be_wasm_shadow_soft():
    return al_wrap((xa_be_wasm_shadow_lo() + 65536))

# Absolute address of the with-arena depth TC slot (TC[65496]).
def xa_be_wasm_tc_arena_depth():
    return al_wrap((xa_be_wasm_tc_base() + 65496))

# Absolute address of the FFI cleanup list head TC slot (TC[70064], ffi-cleanup-top).
def xa_be_wasm_tc_ffi_top():
    return al_wrap((xa_be_wasm_tc_base() + 70064))

# Absolute address of the c-str scratch arena top offset (TC[70080]).
def xa_be_wasm_tc_cstr_top():
    return al_wrap((xa_be_wasm_tc_base() + 70080))

# Bytes of a host import record on the shadow stack: {prev record, $fp, arena depth, FFI cleanup head, c-str scratch
# top, $act} at offsets 0..40.
def xa_be_wasm_host_rec_size():
    return 48

# Static message reported by rt_wasm_oob_trap (formatted like rt_fatal_str output).
def xa_be_wasm_msg_oob():
    return "LispError: Memory access out of bounds\n"

# Static message reported by rt_wasm_stack_trap when the shadow stack floor is reached.
def xa_be_wasm_msg_stk():
    return "LispError: Stack overflow\n"

# Type index of the uniform closure signature (env i64, argv i32, argc i32) -> i64.
def xa_be_wasm_clo_type():
    return 0

# Type index of the empty () -> () signature (exception tags).
def xa_be_wasm_void_type():
    return 1

# Exception tag index used to unwind the wasm stack on process exit (unknown-unknown and lib modes).
def xa_be_wasm_exit_tag():
    return 0

# Exception tag index used by catch-return / xa-try non-local exits.
def xa_be_wasm_nlx_tag():
    return 1

# Round up to a multiple of a power-of-two alignment.
def xa_be_wasm_align(n, a):
    return (al_div((n + (a - 1)), a) * a)

# Thread-last friendly map update (`(->> m (xa-be-wasm-mput k v))` == `(put m k v)`).
def xa_be_wasm_mput(k, v, m):
    return map_put(m, k, v)

# Fetch a string-keyed entry from a persistent map context, or nil.
def xa_be_wasm_mg(m, k):
    return m.get(k)

# Concatenate three strings.
def xa_be_wasm_cat3(a, b, c):
    return (a + (b + c))

# Prepend every element of a forward list onto a reversed accumulator.
def xa_be_wasm_revcat(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_be_wasm_revcat(tail(xs), cons(head(xs), acc))

# Append a reversed-accumulator fragment (newest first) onto another reversed accumulator.
def xa_be_wasm_acc_append(frag_rev, acc):
    return xa_be_wasm_revcat(reverse(frag_rev), acc)

# Map an AIR type to its wasm valtype byte (126 i64 for val/int/ptr, 127 i32 for b1, 124 f64, 125 f32, 123 v128).
def xa_be_wasm_vt(ty):
    s = (ty if stringp(ty) else (str(ty) if symbolp(ty) else ("vec" if pairp(ty) else "val")))
    if al_equal(s, "f64"):
        return 124
    elif al_equal(s, "f32"):
        return 125
    elif al_equal(s, "b1"):
        return 127
    elif al_equal(s, "vec"):
        return 123
    else:
        return 126

# Normalize an AIR type to a plain string name ("vec" for SIMD vector types).
def xa_be_wasm_tyname(ty):
    if stringp(ty):
        return ty
    elif symbolp(ty):
        return str(ty)
    elif pairp(ty):
        return "vec"
    else:
        return "val"

# Map an AIR result-type list to the wasm result list (first result only; extras travel in $mv globals).
def xa_be_wasm_res_vts(rets):
    if (rets is None):
        return None
    else:
        return [xa_be_wasm_vt(head(rets))]

# Map an AIR parameter list ((name type facts) ...) to wasm valtypes.
def xa_be_wasm_param_vts(params, acc):
    if (params is None):
        return reverse(acc)
    else:
        return xa_be_wasm_param_vts(tail(params), cons(xa_be_wasm_vt(xa_air_v_param_type(head(params))), acc))

# Return a list of n copies of x.
def xa_be_wasm_repeat(x, n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_be_wasm_repeat(x, al_wrap((n - 1)), cons(x, acc))

# Push an address placeholder for data label `lbl` + `addend` as an `i64.const` (resolved after data layout).
def xa_be_wasm_addr64(lbl, addend, acc):
    return cons([sym("a64"), lbl, addend], acc)

# Push an address placeholder for data label `lbl` + `addend` as an `i32.const`.
def xa_be_wasm_addr32(lbl, addend, acc):
    return cons([sym("a32"), lbl, addend], acc)

# Expand a reversed body accumulator with address placeholders into a forward byte list using `amap`.
def xa_be_wasm_resolve_body(rev, amap, out):
    if (rev is None):
        return out
    else:
        x = head(rev)
        if pairp(x):
            lbl = nth(1, x)
            a = amap.get(lbl)
            _ = (raise_err(("xa-be-wasm: unresolved data label " + str(lbl))) if (a is None) else True)
            v = (a + nth(2, x))
            bs = (
                xa_obj_wasm_i64_const(v, None)
                if al_eq(head(x), sym("a64"))
                else xa_obj_wasm_i32_const(v, None)
            )
            return xa_be_wasm_resolve_body(tail(rev), amap, xa_be_wasm_revcat(bs, out))
        else:
            return xa_be_wasm_resolve_body(tail(rev), amap, cons(x, out))

# Return types of the hand-written wasm intrinsics called from Alien-S routines (added to the lowering sigs).
def xa_be_wasm_intrinsic_sigs(m):
    __th_1 = m
    __th_2 = xa_sb_put("rt_wasm_memory_size", ["i64"], __th_1)
    __th_3 = xa_sb_put("rt_wasm_memory_grow", ["i64"], __th_2)
    __th_4 = xa_sb_put("rt_wasm_host_write", ["i64"], __th_3)
    __th_5 = xa_sb_put("rt_wasm_host_read", ["i64"], __th_4)
    __th_6 = xa_sb_put("rt_wasm_host_exit", None, __th_5)
    return xa_sb_put("rt_wasm_clock_ns", ["i64"], __th_6)

# Wasm emulation of the Linux syscalls the portable runtime issues, plus fail-closed reporting helpers.
def xa_be_wasm_rt_sys_routines():
    return [
        [
            sym("routine"),
            "rt_wasm_sys_mmap",
            [
                [sym("addr"), sym("i64")],
                [sym("len"), sym("i64")],
                [sym("prot"), sym("i64")],
                [sym("flags"), sym("i64")],
                [sym("fd"), sym("i64")],
                [sym("off"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("!="), sym("fd"), -1], [sym("ret"), -19]],
            [sym("if"), [sym("<="), sym("len"), 0], [sym("ret"), -22]],
            [sym("if"), [sym("u>"), sym("len"), 1073741824], [sym("ret"), -12]],
            [
                sym("let*"),
                [
                    [sym("sz"), sym("i64"), [sym("and"), [sym("+"), sym("len"), 4095], -4096]],
                    [sym("prev"), sym("i64"), [sym("sym-addr"), "rt_wasm_mm_free"]],
                    [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0]]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("let"),
                        [
                            [sym("csz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]],
                            [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]
                        ],
                        [
                            sym("if"),
                            [sym("u>="), sym("csz"), sym("sz")],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("u>"), sym("csz"), sym("sz")],
                                    [
                                        sym("let"),
                                        [[sym("rem"), sym("i64"), [sym("+"), sym("cur"), sym("sz")]]],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rem")], 0, sym("nxt")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rem")], 8, [sym("-"), sym("csz"), sym("sz")]],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0, sym("rem")]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0, sym("nxt")]
                                ],
                                [sym("memset"), [sym("i64->ptr"), sym("cur")], 0, sym("sz")],
                                [sym("ret"), sym("cur")]
                            ]
                        ],
                        [sym("set!"), sym("prev"), sym("cur")],
                        [sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("brk"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_wasm_mm_brk"]], 0]
                        ],
                        [sym("top"), sym("i64"), [sym("shl"), [sym("call"), "rt_wasm_memory_size"], 16]],
                        [sym("need"), sym("i64"), [sym("+"), sym("brk"), sym("sz")]]
                    ],
                    [
                        sym("if"),
                        [sym("u>"), sym("need"), sym("top")],
                        [
                            sym("let"),
                            [[sym("pages"), sym("i64"), [sym("shr"), [sym("-"), [sym("+"), sym("need"), 65535], sym("top")], 16]]],
                            [sym("if"), [sym("<"), [sym("call"), "rt_wasm_memory_grow", sym("pages")], 0], [sym("ret"), -12]]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_wasm_mm_brk"]], 0, sym("need")],
                    [sym("ret"), sym("brk")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_wasm_sys_munmap",
            [[sym("addr"), sym("i64")], [sym("len"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("or"), [sym("<="), sym("len"), 0], [sym("!="), [sym("and"), sym("addr"), 4095], 0]],
                [sym("ret"), -22]
            ],
            [
                sym("let"),
                [
                    [sym("sz"), sym("i64"), [sym("and"), [sym("+"), sym("len"), 4095], -4096]],
                    [sym("head"), sym("i64"), [sym("sym-addr"), "rt_wasm_mm_free"]]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("addr")],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("head")], 0]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("addr")], 8, sym("sz")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("head")], 0, sym("addr")],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_wasm_sys_write",
            [[sym("fd"), sym("i64")], [sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("<"), sym("n"), 0], [sym("ret"), -22]],
            [sym("tailcall"), "rt_wasm_host_write", sym("fd"), sym("buf"), sym("n")]
        ],
        [
            sym("routine"),
            "rt_wasm_sys_read",
            [[sym("fd"), sym("i64")], [sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("<"), sym("n"), 0], [sym("ret"), -22]],
            [sym("tailcall"), "rt_wasm_host_read", sym("fd"), sym("buf"), sym("n")]
        ],
        [
            sym("routine"),
            "rt_wasm_sys_exit_group",
            [[sym("code"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("call-void"), "rt_wasm_host_exit", sym("code")],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_wasm_sys_exit",
            [[sym("code"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("call-void"), "rt_wasm_host_exit", sym("code")],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_wasm_sys_clock_gettime",
            [[sym("clk"), sym("i64")], [sym("ts"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("ns"), sym("i64"), [sym("call"), "rt_wasm_clock_ns", sym("clk")]]],
                [sym("if"), [sym("<"), sym("ns"), 0], [sym("ret"), sym("ns")]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, [sym("udiv"), sym("ns"), 1000000000]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8, [sym("urem"), sym("ns"), 1000000000]],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_wasm_retguard",
            [[sym("v"), sym("val")], [sym("code"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]],
                    [
                        sym("kd"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("=="), sym("tg"), 5],
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248],
                            -1
                        ]
                    ]
                ],
                [sym("if"), [sym("=="), sym("code"), 0], [sym("ret"), sym("v")]],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 1],
                    [
                        sym("progn"),
                        [sym("if"), [sym("=="), sym("tg"), 0], [sym("ret"), sym("v")]],
                        [sym("call-void"), "rt_err_i64_val", sym("w")],
                        [sym("ret"), sym("v")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 2],
                    [sym("if"), [sym("=="), sym("kd"), 216], [sym("ret"), sym("v")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 3],
                    [sym("if"), [sym("=="), sym("tg"), 2], [sym("ret"), sym("v")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 4],
                    [sym("if"), [sym("=="), sym("tg"), 3], [sym("ret"), sym("v")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 5],
                    [sym("if"), [sym("=="), sym("tg"), 1], [sym("ret"), sym("v")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 6],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("w"), 7], [sym("=="), sym("tg"), 1]],
                        [sym("ret"), sym("v")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 7],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("kd"), 104], [sym("=="), sym("kd"), 120], [sym("=="), sym("kd"), 152]],
                        [sym("ret"), sym("v")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 8],
                    [sym("if"), [sym("=="), sym("kd"), 168], [sym("ret"), sym("v")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 9],
                    [sym("if"), [sym("=="), sym("tg"), 4], [sym("ret"), sym("v")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 10],
                    [sym("if"), [sym("=="), sym("kd"), 200], [sym("ret"), sym("v")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 11],
                    [sym("if"), [sym("=="), sym("kd"), 72], [sym("ret"), sym("v")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 12],
                    [sym("if"), [sym("=="), sym("kd"), 136], [sym("ret"), sym("v")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 13],
                    [sym("if"), [sym("=="), sym("kd"), 56], [sym("ret"), sym("v")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 14],
                    [sym("if"), [sym("=="), sym("kd"), 88], [sym("ret"), sym("v")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 15],
                    [sym("if"), [sym("=="), sym("kd"), 184], [sym("ret"), sym("v")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 16],
                    [sym("if"), [sym("=="), sym("kd"), 248], [sym("ret"), sym("v")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 17],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("tg"), 0], [sym("=="), sym("tg"), 6], [sym("=="), sym("kd"), 216]],
                        [sym("ret"), sym("v")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 18],
                    [sym("if"), [sym("=="), sym("tg"), 6], [sym("ret"), sym("v")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 19],
                    [sym("if"), [sym("=="), sym("kd"), 176], [sym("ret"), sym("v")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 20],
                    [sym("if"), [sym("=="), sym("kd"), 120], [sym("ret"), sym("v")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("code"), 21],
                    [sym("if"), [sym("=="), sym("kd"), 152], [sym("ret"), sym("v")]]
                ],
                [sym("call-void"), "rt_err_type"],
                [sym("ret"), sym("v")]
            ]
        ]
    ]

# Wasm replacements for portable runtime routines whose portable bodies need host libc or native stacks.
def xa_be_wasm_rt_override_routines():
    return [
        [
            sym("routine"),
            "rt_pal_stack_limit_raw",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("ret"), 266240]
        ],
        [
            sym("routine"),
            "rt_pal_stack_limit",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), 266240]
        ],
        [
            sym("routine"),
            "rt_b_sys_time_ns",
            None,
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 1],
            [
                sym("let"),
                [[sym("ns"), sym("i64"), [sym("call"), "rt_wasm_clock_ns", 1]]],
                [
                    sym("if"),
                    [sym("<"), sym("ns"), 0],
                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("sar"), [sym("shl"), sym("ns"), 3], 3], sym("ns")],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("ns"), 3]]]
                ],
                [sym("tailcall"), "rt_u64_to_val", sym("ns")]
            ]
        ],
        [
            sym("routine"),
            "rt_print_backtrace",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_pal_init_fsgsbase",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_sigaction_ign_pipe",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_init_main_stk",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_main_stk_limit"]], 0, 266240],
            [sym("tc-store"), sym("stack-limit"), 266240],
            [sym("ret")]
        ]
    ]

# Collect every SSA variable name referenced by a parsed operand (vars, block refs, switch arms) onto acc.
def xa_be_wasm_op_vars(op, acc):
    if (not pairp(op)):
        return acc
    elif al_eq(head(op), sym("var")):
        return cons(nth(1, op), acc)
    elif al_eq(head(op), sym("blk-ref")):
        return xa_be_wasm_ops_vars(nth(2, op), acc)
    elif symbolp(head(op)):
        return xa_be_wasm_ops_vars(tail(op), acc)
    else:
        return xa_be_wasm_ops_vars(op, acc)

# Collect SSA variable names referenced by a list of operands.
def xa_be_wasm_ops_vars(ops, acc):
    if (not pairp(ops)):
        return acc
    else:
        return xa_be_wasm_ops_vars(tail(ops), xa_be_wasm_op_vars(head(ops), acc))

# Collect block-ref target names reachable from an operand tree onto acc.
def xa_be_wasm_op_brefs(op, acc):
    if (not pairp(op)):
        return acc
    elif al_eq(head(op), sym("blk-ref")):
        return cons(nth(1, op), acc)
    elif al_eq(head(op), sym("var")):
        return acc
    elif symbolp(head(op)):
        return xa_be_wasm_ops_brefs(tail(op), acc)
    else:
        return xa_be_wasm_ops_brefs(op, acc)

# Collect block-ref target names from a list of operands.
def xa_be_wasm_ops_brefs(ops, acc):
    if (not pairp(ops)):
        return acc
    else:
        return xa_be_wasm_ops_brefs(tail(ops), xa_be_wasm_op_brefs(head(ops), acc))

# Return the successor block names of a terminator (empty for ret/tailcall/trap/unreachable).
def xa_be_wasm_term_succs(tm):
    if (tm is None):
        return None
    else:
        return reverse(xa_be_wasm_ops_brefs(xa_air_term_args(tm), None))

# Return the AIR type string of a value name from the function value table (defaults to "val").
def xa_be_wasm_vty(name, valtbl):
    e = (None if (valtbl is None) else valtbl.get(name))
    if (e is None):
        return "val"
    else:
        return xa_be_wasm_tyname(nth(1, e))

# Test whether a value name is GC-traced (AIR type val).
def xa_be_wasm_val_p(name, valtbl):
    return al_equal(xa_be_wasm_vty(name, valtbl), "val")

# Runtime routines proven not to collect (wasm intrinsics, sys emulation, and the AArch64 kit's nogc list).
def xa_be_wasm_rt_nogc_p(nm):
    return (
        True
        if ((al_len(nm) >= 8) and
            al_equal(al_sub(nm, 0, 8), "rt_wasm_") and
            (not al_equal(nm, "rt_wasm_retguard")))
        else (True if al_equal(nm, "rt_rem_slot") else xa_be_a64_rt_nogc_p(nm))
    )

# Classify whether an instruction is a GC safepoint (may allocate or move objects).
def xa_be_wasm_safepoint_p(ins):
    op = str(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    if (al_equal(op, "call") or
        al_equal(op, "call.u") or
        al_equal(op, "call.clo") or
        al_equal(op, "h.mv.call") or
        al_equal(op, "call.ext") or
        al_equal(op, "l.alloc") or
        al_equal(op, "l.alloc.fill") or
        al_equal(op, "h.arena.enter") or
        al_equal(op, "h.arena.exit")):
        return True
    elif al_equal(op, "h.clo.new"):
        return al_bool((xa_list_len(args) > 1))
    elif al_equal(op, "call.rt"):
        nm = xa_air_v_callee_name(args)
        return al_bool((not (stringp(nm) and al_truthy(xa_be_wasm_rt_nogc_p(nm)))))
    else:
        return None

# Val operands that must survive (be reloaded after) a safepoint because the op consumes them after allocating.
def xa_be_wasm_post_uses(ins, valtbl):
    op = str(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    if al_equal(op, "h.clo.new"):
        return xa_be_wasm_filter_vals(xa_be_wasm_ops_vars(tail(args), None), valtbl, None)
    elif al_equal(op, "l.alloc.fill"):
        return xa_be_wasm_filter_vals(xa_be_wasm_ops_vars(tail(tail(args)), None), valtbl, None)
    else:
        return None

# Keep only val-typed names from a list.
def xa_be_wasm_filter_vals(names, valtbl, acc):
    if (names is None):
        return acc
    elif al_truthy(xa_be_wasm_val_p(head(names), valtbl)):
        return xa_be_wasm_filter_vals(tail(names), valtbl, cons(head(names), acc))
    else:
        return xa_be_wasm_filter_vals(tail(names), valtbl, acc)

# Add a list of names to a set map.
def xa_be_wasm_set_add_list(names, m):
    if (names is None):
        return m
    else:
        return xa_be_wasm_set_add_list(tail(names), map_put(m, head(names), True))

# Remove a list of names from a set map.
def xa_be_wasm_set_del_list(names, m):
    if (names is None):
        return m
    else:
        return xa_be_wasm_set_del_list(tail(names), map_del(m, head(names)))

# Union of set maps b into a.
def xa_be_wasm_set_union(a, b):
    return xa_be_wasm_set_add_list(map_keys(b), a)

# Names of an instruction's destinations.
def xa_be_wasm_dst_names(dsts, acc):
    if (dsts is None):
        return reverse(acc)
    else:
        return xa_be_wasm_dst_names(tail(dsts), cons(xa_air_v_dst_name(head(dsts)), acc))

# Names of a block's parameters.
def xa_be_wasm_param_names(ps, acc):
    if (ps is None):
        return reverse(acc)
    else:
        return xa_be_wasm_param_names(tail(ps), cons(xa_air_v_param_name(head(ps)), acc))

# Compute (gen . kill) val sets of one block (gen = upward-exposed val uses).
def xa_be_wasm_blk_genkill(blk, valtbl):
    insts = xa_air_blk_insts(blk)
    kill0 = xa_be_wasm_set_add_list(xa_be_wasm_param_names(xa_air_blk_params(blk), None), {})
    r = xa_be_wasm_genkill_loop(insts, 0, xa_air_v_ninsts(insts), valtbl, {}, kill0)
    tm = xa_air_blk_term(blk)
    tuses = (
        None
        if (tm is None)
        else xa_be_wasm_filter_vals(xa_be_wasm_ops_vars(xa_air_term_args(tm), None), valtbl, None)
    )
    gen = xa_be_wasm_gen_add(tuses, tail(r), head(r))
    return cons(gen, tail(r))

# Add uses not yet killed to gen.
def xa_be_wasm_gen_add(uses, kill, gen):
    if (uses is None):
        return gen
    elif (not (kill.get(head(uses)) is None)):
        return xa_be_wasm_gen_add(tail(uses), kill, gen)
    else:
        return xa_be_wasm_gen_add(tail(uses), kill, map_put(gen, head(uses), True))

# Walk a block's instructions forward accumulating (gen . kill).
def xa_be_wasm_genkill_loop(insts, i, n, valtbl, gen, kill):
    if (i >= n):
        return cons(gen, kill)
    else:
        ins = xa_air_v_inst_at(insts, i)
        uses = xa_be_wasm_filter_vals(xa_be_wasm_ops_vars(xa_air_inst_args(ins), None), valtbl, None)
        gen1 = xa_be_wasm_gen_add(uses, kill, gen)
        kill1 = xa_be_wasm_set_add_list(xa_be_wasm_dst_names(xa_air_inst_dsts(ins), None), kill)
        return xa_be_wasm_genkill_loop(insts, al_wrap((i + 1)), n, valtbl, gen1, kill1)

# Build per-block vectors: names, succ index lists, gen and kill sets.
def xa_be_wasm_cfg_info(blks, valtbl):
    n = xa_air_v_nblks(blks)
    bidx = xa_be_wasm_bidx_loop(blks, 0, n, {})
    return [n, bidx, xa_be_wasm_blk_infos(blks, 0, n, bidx, valtbl, {})]

# Map block names to dispatcher indices.
def xa_be_wasm_bidx_loop(blks, i, n, m):
    if (i >= n):
        return m
    else:
        return xa_be_wasm_bidx_loop(blks, al_wrap((i + 1)), n, map_put(m, xa_air_blk_name(xa_air_v_blk_at(blks, i)), i))

# Per-block (succ-indices gen kill) records as an index-keyed map.
def xa_be_wasm_blk_infos(blks, i, n, bidx, valtbl, acc):
    if (i >= n):
        return acc
    else:
        b = xa_air_v_blk_at(blks, i)
        succs = xa_be_wasm_names_to_idx(xa_be_wasm_term_succs(xa_air_blk_term(b)), bidx, None)
        gk = xa_be_wasm_blk_genkill(b, valtbl)
        return xa_be_wasm_blk_infos(blks, al_wrap((i + 1)), n, bidx, valtbl, map_put(acc, i, [succs, head(gk), tail(gk)]))

# Translate block names to indices.
def xa_be_wasm_names_to_idx(names, bidx, acc):
    if (names is None):
        return reverse(acc)
    else:
        i = bidx.get(head(names))
        if (i is None):
            raise RuntimeError(("xa-be-wasm: unknown block target " + str(head(names))))
        else:
            return xa_be_wasm_names_to_idx(tail(names), bidx, cons(i, acc))

# Fetch the live-in set of block i (empty map when not yet computed).
def xa_be_wasm_set_of(livein, i):
    s = livein.get(i)
    if (s is None):
        return {}
    else:
        return s

# Live-out of block i = union of successor live-ins.
def xa_be_wasm_live_out(succs, livein, acc):
    if (succs is None):
        return acc
    else:
        return xa_be_wasm_live_out(tail(succs), livein, xa_be_wasm_set_union(acc, xa_be_wasm_set_of(livein, head(succs))))

# One backward sweep of live-in recomputation; returns (changed-p . livein-vec).
def xa_be_wasm_live_sweep(infos, livein, i, changed):
    if (i < 0):
        return cons(changed, livein)
    else:
        inf = infos.get(i)
        out = xa_be_wasm_live_out(nth(0, inf), livein, {})
        in_ = xa_be_wasm_set_union(nth(1, inf), xa_be_wasm_set_del_list(map_keys(nth(2, inf)), out))
        old = xa_be_wasm_set_of(livein, i)
        same = al_bool(al_num_eq(al_len(map_keys(in_)), al_len(map_keys(old))))
        if al_truthy(same):
            return xa_be_wasm_live_sweep(infos, livein, al_wrap((i - 1)), changed)
        else:
            return xa_be_wasm_live_sweep(infos, map_put(livein, i, in_), al_wrap((i - 1)), True)

# Iterate live-in sweeps to a fixed point (sets only grow, so equal sizes mean equal sets).
def xa_be_wasm_live_fix(infos, livein, n):
    r = xa_be_wasm_live_sweep(infos, livein, al_wrap((n - 1)), None)
    if al_truthy(head(r)):
        return xa_be_wasm_live_fix(infos, tail(r), n)
    else:
        return tail(r)

# Backward walk over one block recording, for each safepoint instruction, the val names live across it.
def xa_be_wasm_across_blk(insts, i, live, valtbl, bi, acc):
    if (i < 0):
        return acc
    else:
        ins = xa_air_v_inst_at(insts, i)
        dn = xa_be_wasm_dst_names(xa_air_inst_dsts(ins), None)
        after = xa_be_wasm_set_del_list(dn, live)
        acc1 = (
            (
                lambda xs:
                    map_put(acc, al_wrap((al_wrap((bi * 100000)) + i)), map_keys(xs))
            )(xa_be_wasm_set_add_list(xa_be_wasm_post_uses(ins, valtbl), after))
            if al_truthy(xa_be_wasm_safepoint_p(ins))
            else acc
        )
        uses = xa_be_wasm_filter_vals(xa_be_wasm_ops_vars(xa_air_inst_args(ins), None), valtbl, None)
        before = xa_be_wasm_set_add_list(uses, after)
        return xa_be_wasm_across_blk(insts, al_wrap((i - 1)), before, valtbl, bi, acc1)

# Compute the across map (key bi*100000+ii -> val names) over all blocks.
def xa_be_wasm_across_all(blks, infos, livein, i, n, valtbl, acc):
    if (i >= n):
        return acc
    else:
        b = xa_air_v_blk_at(blks, i)
        inf = infos.get(i)
        out = xa_be_wasm_live_out(nth(0, inf), livein, {})
        tm = xa_air_blk_term(b)
        tuses = (
            None
            if (tm is None)
            else xa_be_wasm_filter_vals(xa_be_wasm_ops_vars(xa_air_term_args(tm), None), valtbl, None)
        )
        live = xa_be_wasm_set_add_list(tuses, out)
        insts = xa_air_blk_insts(b)
        return xa_be_wasm_across_all(blks, infos, livein, al_wrap((i + 1)), n, valtbl, xa_be_wasm_across_blk(insts, al_wrap((xa_air_v_ninsts(insts) - 1)), live, valtbl, i, acc))

# Assign one shadow slot per val name appearing in any across set, returning (slot-map . K).
def xa_be_wasm_assign_slots(keys, across, m, k):
    if (keys is None):
        return cons(m, k)
    else:
        r = xa_be_wasm_assign_names(across.get(head(keys)), m, k)
        return xa_be_wasm_assign_slots(tail(keys), across, head(r), tail(r))

# Assign slots to fresh names.
def xa_be_wasm_assign_names(names, m, k):
    if (names is None):
        return cons(m, k)
    elif (not (m.get(head(names)) is None)):
        return xa_be_wasm_assign_names(tail(names), m, k)
    else:
        return xa_be_wasm_assign_names(tail(names), map_put(m, head(names), k), al_wrap((k + 1)))

# Local index of an SSA value in the current function (error when unknown).
def xa_be_wasm_loc(name, fx):
    i = fx.get("loc").get(name)
    if (i is None):
        raise RuntimeError(("xa-be-wasm: unknown SSA value " + str(name) + " in " + str(fx.get("name"))))
    else:
        return i

# Wasm valtype of an SSA value's local.
def xa_be_wasm_lvt(name, fx):
    v = fx.get("lvt").get(name)
    if (v is None):
        return 126
    else:
        return v

# Convert the value on the wasm stack from valtype `from` to valtype `to` (bit-preserving moves).
def xa_be_wasm_conv(from_, to, acc):
    if al_num_eq(from_, to):
        return acc
    elif (al_num_eq(from_, 127) and al_num_eq(to, 126)):
        return cons(173, acc)
    elif (al_num_eq(from_, 126) and al_num_eq(to, 127)):
        return cons(167, acc)
    elif (al_num_eq(from_, 126) and al_num_eq(to, 124)):
        return cons(191, acc)
    elif (al_num_eq(from_, 124) and al_num_eq(to, 126)):
        return cons(189, acc)
    elif (al_num_eq(from_, 126) and al_num_eq(to, 125)):
        return cons(190, cons(167, acc))
    elif (al_num_eq(from_, 125) and al_num_eq(to, 126)):
        return cons(172, cons(188, acc))
    elif (al_num_eq(from_, 127) and al_num_eq(to, 125)):
        return cons(190, acc)
    elif (al_num_eq(from_, 125) and al_num_eq(to, 127)):
        return cons(188, acc)
    elif (al_num_eq(from_, 124) and al_num_eq(to, 125)):
        return cons(182, acc)
    elif (al_num_eq(from_, 125) and al_num_eq(to, 124)):
        return cons(187, acc)
    elif (al_num_eq(from_, 127) and al_num_eq(to, 124)):
        return cons(191, cons(173, acc))
    elif (al_num_eq(from_, 124) and al_num_eq(to, 127)):
        return cons(167, cons(189, acc))
    else:
        raise RuntimeError(("xa-be-wasm: unsupported value conversion " + str(from_) + " -> " + str(to)))

# Load an 8-byte cell at a data label (`i32.const addr; i64.load`).
def xa_be_wasm_load_cell(lbl, acc):
    return xa_obj_wasm_mem(41, 3, 0, xa_be_wasm_addr32(lbl, 0, acc))

# Decode an imm-f payload string into its IEEE-754 64-bit pattern.
def xa_be_wasm_fbits(a1):
    sp = xa_be_a64_float_special_bits(a1)
    if (not (sp is None)):
        return sp
    elif al_truthy(xa_air_hex_imm_p(a1)):
        return xa_be_a64_parse_hex_i64(a1)
    else:
        return xa_be_a64_f64_to_bits(f64(a1))

# Allocate a fresh data label with prefix through the cmod id counter, returning (lbl . mc).
def xa_be_wasm_new_lbl(pfx, mc):
    lp = xa_cmod_next_id(mc.get("cmod"))
    cm = tail(lp)
    return cons(xa_obj_sym(pfx, head(lp), cm), map_put(mc, "cmod", cm))

# Append one data IR record to the cmod data section held in mc.
def xa_be_wasm_emit_data(rec, mc):
    return map_put(mc, "cmod", xa_cmod_emit_data(rec, mc.get("cmod")))

# Push a boxed f64 constant (static 16-byte box object, tag 5) as an i64 val.
def xa_be_wasm_static_f64_box(bits, mc, acc):
    lp = xa_be_wasm_new_lbl("xbw_df64_", mc)
    lbl = head(lp)
    mc1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    xa_be_wasm_emit_data([46, bits], __th_4)
                            )(xa_be_wasm_emit_data([46, 4312], __th_3))
                    )(xa_be_wasm_emit_data([0, lbl], __th_2))
            )(xa_be_wasm_emit_data([50], __th_1))
    )(tail(lp))
    return cons(xa_be_wasm_addr64(lbl, 5, acc), mc1)

# Push a static string object pointer (tag 2), using the empty-string singleton for "".
def xa_be_wasm_str_const(s, mc, acc):
    if al_num_eq(al_len(s), 0):
        return cons(xa_be_wasm_load_cell("rt_val_empty_str", acc), mc)
    else:
        pr = xa_cmod_intern_str(s, mc.get("cmod"))
        cm = tail(pr)
        lbl = xa_obj_sym("xstr_", head(pr), cm)
        return cons(xa_be_wasm_addr64(lbl, 2, acc), map_put(mc, "cmod", cm))

# Push an interned symbol value (loaded from its startup-initialized xsym_ slot, or rt_val_t for t).
def xa_be_wasm_sym_const(s, mc, acc):
    low = string_downcase(s)
    if al_equal(low, "t"):
        return cons(xa_be_wasm_load_cell("rt_val_t", acc), mc)
    else:
        pr = xa_cmod_intern_sym(low, mc.get("cmod"))
        cm = tail(pr)
        lbl = xa_obj_sym("xsym_", head(pr), cm)
        return cons(xa_be_wasm_load_cell(lbl, acc), map_put(mc, "cmod", cm))

# Push an integer as a tagged val: inline fixnum or a startup-parsed BigInt slot.
def xa_be_wasm_int_val(n, mc, acc):
    if al_truthy(xa_be_a64_fixnum_fits(n)):
        return cons(xa_obj_wasm_i64_const((n * 8), acc), mc)
    else:
        pr = xa_cmod_intern_big(number_to_string(n), mc.get("cmod"))
        cm = tail(pr)
        lbl = xa_obj_sym("xbig_", head(pr), cm)
        return cons(xa_be_wasm_load_cell(lbl, acc), map_put(mc, "cmod", cm))

# Push a static typed-vector object (u8/i32/i64) built from payload as a tagged val.
def xa_be_wasm_tvec_const(kind, payload, mc, acc):
    lp = xa_be_wasm_new_lbl("xbw_dtv_", mc)
    lbl = head(lp)
    xs = (None if (payload is None) else xa_be_a64_vec_to_list(payload))
    n = xa_list_len(xs)
    knum = (248 if al_equal(kind, "u8-vec") else (184 if al_equal(kind, "i32-vec") else 136))
    eb = (1 if al_equal(kind, "u8-vec") else (4 if al_equal(kind, "i32-vec") else 8))
    aligned = xa_be_a64_align_up((16 + (n * eb)), 8)
    hdr = (knum + (aligned * 256))
    mc1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (lambda __th_4: xa_be_wasm_emit_data([46, n], __th_4))(xa_be_wasm_emit_data([46, hdr], __th_3))
                    )(xa_be_wasm_emit_data([0, lbl], __th_2))
            )(xa_be_wasm_emit_data([50], __th_1))
    )(tail(lp))
    cm = mc1.get("cmod")
    cm2 = (xa_be_a64_emit_byte_list_data(xs, cm) if al_equal(kind, "u8-vec") else (xa_be_a64_emit_i32_list_data(xs, cm) if al_equal(kind, "i32-vec") else xa_be_a64_emit_i64_list_data(xs, cm)))
    return cons(xa_be_wasm_addr64(lbl, 5, acc), map_put(mc1, "cmod", cm2))

# Push the value of a (data LABEL) operand according to its data-map kind (port of the AArch64 kit's rules).
def xa_be_wasm_data_const(lbl, boxed, fx, mc, acc):
    dm = fx.get("dm")
    entry = (None if (dm is None) else dm.get(lbl))
    if (entry is None):
        raise RuntimeError(("unsupported on wasm32: unresolved AIR data label " + str(lbl)))
    else:
        kind = nth(0, entry)
        payload = nth(1, entry)
        if al_equal(kind, "string"):
            return xa_be_wasm_str_const(payload, mc, acc)
        elif al_equal(kind, "bytes"):
            if stringp(payload):
                return xa_be_wasm_str_const(payload, mc, acc)
            else:
                return xa_be_wasm_str_const(xa_be_wasm_bytes_to_str(xa_be_a64_vec_to_list(payload), None), mc, acc)
        elif al_equal(kind, "raw"):
            if numberp(payload):
                return cons(xa_obj_wasm_i64_const(payload, acc), mc)
            elif stringp(payload):
                lp = xa_be_wasm_new_lbl("xbw_dr_", mc)
                l2 = head(lp)
                mc1 = tail(lp)
                cm = xa_be_a64_emit_raw_str_data(l2, payload, mc1.get("cmod"))
                return cons(xa_be_wasm_addr64(l2, 0, acc), map_put(mc1, "cmod", cm))
            elif (pairp(payload) or vecp(payload)):
                lp = xa_be_wasm_new_lbl("xbw_dr_", mc)
                l2 = head(lp)
                mc1 = (
                    lambda __th_1:
                        (lambda __th_2: xa_be_wasm_emit_data([0, l2], __th_2))(xa_be_wasm_emit_data([50], __th_1))
                )(tail(lp))
                cm = xa_be_a64_emit_byte_list_data(xa_be_a64_vec_to_list(payload), mc1.get("cmod"))
                return cons(xa_be_wasm_addr64(l2, 0, acc), map_put(mc1, "cmod", cm))
            else:
                return cons(xa_obj_wasm_i64_const(0, acc), mc)
        elif al_equal(kind, "symbol"):
            return xa_be_wasm_sym_const(str(payload), mc, acc)
        elif al_equal(kind, "bigint"):
            dec = (payload if stringp(payload) else number_to_string(payload))
            pr = xa_cmod_intern_big(dec, mc.get("cmod"))
            cm = tail(pr)
            return cons(xa_be_wasm_load_cell(xa_obj_sym("xbig_", head(pr), cm), acc), map_put(mc, "cmod", cm))
        elif al_equal(kind, "f64"):
            bits = xa_be_wasm_fbits((f64_to_str(payload) if f64p(payload) else str(payload)))
            if al_truthy(boxed):
                return xa_be_wasm_static_f64_box(bits, mc, acc)
            else:
                return cons(xa_obj_wasm_i64_const(bits, acc), mc)
        elif (al_equal(kind, "u8-vec") or al_equal(kind, "i32-vec") or al_equal(kind, "i64-vec")):
            return xa_be_wasm_tvec_const(kind, payload, mc, acc)
        elif (al_equal(kind, "pair") or al_equal(kind, "vec") or al_equal(kind, "map")):
            qv = xa_be_a64_norm_qval(payload)
            pr = xa_cmod_add_quote(qv, mc.get("cmod"))
            cm = tail(pr)
            return cons(xa_be_wasm_load_cell(xa_obj_sym("xq_", head(pr), cm), acc), map_put(mc, "cmod", cm))
        else:
            return cons(xa_obj_wasm_i64_const(7, acc), mc)

# Convert a list of byte integers into a byte string.
def xa_be_wasm_bytes_to_str(xs, acc):
    if (xs is None):
        return bytes_concat(reverse(acc))
    else:
        return xa_be_wasm_bytes_to_str(tail(xs), cons(bytes_byte(head(xs)), acc))

# Push operand `op` converted to valtype `want` (126/127/124/125/123); `boxed` selects val immediates
# (fixnum ints, boxed floats) as for h.const. Returns (acc . mc).
def xa_be_wasm_op(op, want, boxed, fx, mc, acc):
    tag = xa_air_v_op_tag(op)
    a1 = xa_air_v_op_arg1(op)
    if al_eq(tag, sym("var")):
        return cons(
            xa_be_wasm_conv(xa_be_wasm_lvt(a1, fx), want, xa_obj_wasm_local_get(xa_be_wasm_loc(a1, fx), acc)),
            mc
        )
    elif al_eq(tag, sym("imm-i")):
        if al_truthy(boxed):
            r = xa_be_wasm_int_val(a1, mc, acc)
            return cons(xa_be_wasm_conv(126, want, head(r)), tail(r))
        elif al_num_eq(want, 127):
            return cons(xa_obj_wasm_i32_const(a1, acc), mc)
        elif al_num_eq(want, 124):
            return cons(xa_obj_wasm_f64_const_bits(xa_be_a64_f64_to_bits(f64(a1)), acc), mc)
        elif al_num_eq(want, 125):
            return cons(cons(182, xa_obj_wasm_f64_const_bits(xa_be_a64_f64_to_bits(f64(a1)), acc)), mc)
        else:
            return cons(xa_obj_wasm_i64_const(a1, acc), mc)
    elif al_eq(tag, sym("imm-f")):
        bits = xa_be_wasm_fbits(a1)
        if al_truthy(boxed):
            r = xa_be_wasm_static_f64_box(bits, mc, acc)
            return cons(xa_be_wasm_conv(126, want, head(r)), tail(r))
        elif al_num_eq(want, 124):
            return cons(xa_obj_wasm_f64_const_bits(bits, acc), mc)
        elif al_num_eq(want, 125):
            return cons(cons(182, xa_obj_wasm_f64_const_bits(bits, acc)), mc)
        elif al_num_eq(want, 127):
            return cons(xa_obj_wasm_i32_const((bits % 4294967296), acc), mc)
        else:
            return cons(xa_obj_wasm_i64_const(bits, acc), mc)
    elif al_eq(tag, sym("imm-nil")):
        return cons(xa_be_wasm_conv(126, want, xa_obj_wasm_i64_const(7, acc)), mc)
    elif al_eq(tag, sym("imm-t")):
        return cons(xa_be_wasm_conv(126, want, xa_be_wasm_load_cell("rt_val_t", acc)), mc)
    elif al_eq(tag, sym("imm-sym")):
        r = xa_be_wasm_sym_const(str(a1), mc, acc)
        return cons(xa_be_wasm_conv(126, want, head(r)), tail(r))
    elif al_eq(tag, sym("imm-str")):
        r = xa_be_wasm_str_const(a1, mc, acc)
        return cons(xa_be_wasm_conv(126, want, head(r)), tail(r))
    elif al_eq(tag, sym("imm-data")):
        r = xa_be_wasm_data_const(a1, boxed, fx, mc, acc)
        return cons(xa_be_wasm_conv(126, want, head(r)), tail(r))
    else:
        raise RuntimeError(("xa-be-wasm: unsupported operand " + str(op)))

# Push a list of operands converted to the given valtype list (raw immediates).
def xa_be_wasm_ops(ops, wants, fx, mc, acc):
    if (ops is None):
        return cons(acc, mc)
    elif (wants is None):
        raise RuntimeError(("xa-be-wasm: too many call arguments in " + str(fx.get("name"))))
    else:
        r = xa_be_wasm_op(head(ops), head(wants), None, fx, mc, acc)
        return xa_be_wasm_ops(tail(ops), tail(wants), fx, tail(r), head(r))

# Store the i64/f64/... value on the stack (valtype `from`) into SSA destination `name`.
def xa_be_wasm_set(name, from_, fx, acc):
    return xa_obj_wasm_local_set(
        xa_be_wasm_loc(name, fx),
        xa_be_wasm_conv(from_, xa_be_wasm_lvt(name, fx), acc)
    )

# Sign-extend the i64 on the stack to the canonical form of a narrow integer type (no-op for 64-bit types).
def xa_be_wasm_wrap(ty, acc):
    if al_equal(ty, "i8"):
        return cons(194, acc)
    elif al_equal(ty, "i16"):
        return cons(195, acc)
    elif al_equal(ty, "i32"):
        return cons(196, acc)
    else:
        return acc

# Byte mask for zero-extending a narrow source type (nil for 64-bit types).
def xa_be_wasm_zmask(ty):
    if al_equal(ty, "i8"):
        return 255
    elif al_equal(ty, "i16"):
        return 65535
    elif al_equal(ty, "i32"):
        return 4294967295
    else:
        return None

# Byte span of one load or store of AIR memory type ty (i8/b1 1, i16 2, i32/f32 4, vec 16, else 8).
def xa_be_wasm_mem_width(ty):
    if (al_equal(ty, "i8") or al_equal(ty, "b1")):
        return 1
    elif al_equal(ty, "i16"):
        return 2
    elif (al_equal(ty, "i32") or al_equal(ty, "f32")):
        return 4
    elif al_equal(ty, "vec"):
        return 16
    else:
        return 8

# Turn the i64 address on the stack into a bounds-checked i32 address for an access of nb bytes (its width plus any
# static memarg offset). An address below 4 KiB, or one whose last byte lies past memory, raises the recoverable
# memory-fault error (rt_wasm_oob_trap leaves through the exit tag) instead of an uncatchable wasm trap, so export-c
# wrappers still unwind their shadow frames, arenas and FFI buffers. The test is (addr - 4096) >u ($memlim4k - nb);
# $memlim4k is always far above nb, so the right side cannot wrap.
def xa_be_wasm_chk_addr(nb, fx, mc, acc):
    ta = fx.get("ta")
    __th_1 = acc
    __th_2 = xa_obj_wasm_local_tee(ta, __th_1)
    __th_3 = xa_obj_wasm_i64_const(4096, __th_2)
    __th_4 = xa_obj_wasm_op(125, __th_3)
    __th_5 = xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), __th_4)
    __th_6 = xa_be_wasm_chk_span(nb, __th_5)
    __th_7 = xa_obj_wasm_if(64, __th_6)
    __th_8 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_oob_trap", mc), __th_7)
    __th_9 = xa_obj_wasm_unreachable(__th_8)
    __th_10 = xa_obj_wasm_end(__th_9)
    __th_11 = xa_obj_wasm_local_get(ta, __th_10)
    return xa_obj_wasm_op(167, __th_11)

# Finish the bounds compare of xa-be-wasm-chk-addr ($memlim4k is on the stack above addr - 4096): a one-byte access
# traps on (addr - 4096) >=u $memlim4k, a wider one on (addr - 4096) >u ($memlim4k - nb).
def xa_be_wasm_chk_span(nb, acc):
    if (nb <= 1):
        return xa_obj_wasm_op(90, acc)
    else:
        __th_1 = acc
        __th_2 = xa_obj_wasm_i64_const(nb, __th_1)
        __th_3 = xa_obj_wasm_op(125, __th_2)
        return xa_obj_wasm_op(86, __th_3)

# Raise the memory-fault error unless [ta, ta + n) stays inside linear memory, given that xa-be-wasm-chk-addr has just
# accepted ta and the i64 local n holds a count already known to be <= $memlim4k (so the sum cannot wrap).
def xa_be_wasm_chk_range(n, fx, mc, acc):
    __th_1 = acc
    __th_2 = xa_obj_wasm_local_get(fx.get("ta"), __th_1)
    __th_3 = xa_obj_wasm_i64_const(4096, __th_2)
    __th_4 = xa_obj_wasm_op(125, __th_3)
    __th_5 = xa_obj_wasm_local_get(n, __th_4)
    __th_6 = xa_obj_wasm_op(124, __th_5)
    __th_7 = xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), __th_6)
    __th_8 = xa_obj_wasm_op(86, __th_7)
    __th_9 = xa_obj_wasm_if(64, __th_8)
    __th_10 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_oob_trap", mc), __th_9)
    __th_11 = xa_obj_wasm_unreachable(__th_10)
    return xa_obj_wasm_end(__th_11)

# Push the i32 address base + off (both operands, off typically immediate), checked for an nb-byte access.
def xa_be_wasm_addr(base, off, nb, fx, mc, acc):
    r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc)
    r1 = (
        r0
        if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) and al_num_eq(xa_air_v_op_arg1(off), 0))
        else (
            lambda r:
                cons(cons(124, head(r)), tail(r))
        )(xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0)))
    )
    return cons(xa_be_wasm_chk_addr(nb, fx, tail(r1), head(r1)), tail(r1))

# Push the i32 address base + idx*scale + off, checked for an nb-byte access.
def xa_be_wasm_addrx(base, idx, scale, off, nb, fx, mc, acc):
    r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc)
    r1 = xa_be_wasm_op(idx, 126, None, fx, tail(r0), head(r0))
    r2 = xa_be_wasm_op(scale, 126, None, fx, tail(r1), head(r1))
    a2 = cons(124, cons(126, head(r2)))
    r3 = xa_be_wasm_op(off, 126, None, fx, tail(r2), a2)
    return cons(xa_be_wasm_chk_addr(nb, fx, tail(r3), cons(124, head(r3))), tail(r3))

# Emit a typed load from the i32 address on the stack, leaving the value in its natural valtype.
def xa_be_wasm_load_ty(ty, acc):
    if al_equal(ty, "f64"):
        return xa_obj_wasm_mem(43, 3, 0, acc)
    elif al_equal(ty, "f32"):
        return xa_obj_wasm_mem(42, 2, 0, acc)
    elif al_equal(ty, "i32"):
        return xa_obj_wasm_mem(52, 2, 0, acc)
    elif al_equal(ty, "i16"):
        return xa_obj_wasm_mem(50, 1, 0, acc)
    elif al_equal(ty, "i8"):
        return xa_obj_wasm_mem(48, 0, 0, acc)
    elif al_equal(ty, "b1"):
        __th_1 = acc
        __th_2 = xa_obj_wasm_mem(45, 0, 0, __th_1)
        __th_3 = xa_obj_wasm_i32_const(0, __th_2)
        return xa_obj_wasm_op(71, __th_3)
    elif al_equal(ty, "vec"):
        return xa_obj_wasm_uleb(0, xa_obj_wasm_uleb(4, xa_obj_wasm_uleb(0, cons(253, acc))))
    else:
        return xa_obj_wasm_mem(41, 3, 0, acc)

# Emit a typed store of (i32 address, value) on the stack.
def xa_be_wasm_store_ty(ty, acc):
    if al_equal(ty, "f64"):
        return xa_obj_wasm_mem(57, 3, 0, acc)
    elif al_equal(ty, "f32"):
        return xa_obj_wasm_mem(56, 2, 0, acc)
    elif al_equal(ty, "i32"):
        return xa_obj_wasm_mem(62, 2, 0, acc)
    elif al_equal(ty, "i16"):
        return xa_obj_wasm_mem(61, 1, 0, acc)
    elif al_equal(ty, "i8"):
        return xa_obj_wasm_mem(60, 0, 0, acc)
    elif al_equal(ty, "b1"):
        return xa_obj_wasm_mem(58, 0, 0, acc)
    elif al_equal(ty, "vec"):
        return xa_obj_wasm_uleb(0, xa_obj_wasm_uleb(4, xa_obj_wasm_uleb(11, cons(253, acc))))
    else:
        return xa_obj_wasm_mem(55, 3, 0, acc)

# Valtype produced by xa-be-wasm-load-ty for an AIR memory type.
def xa_be_wasm_mem_vt(ty):
    if al_equal(ty, "f64"):
        return 124
    elif al_equal(ty, "f32"):
        return 125
    elif al_equal(ty, "b1"):
        return 127
    elif al_equal(ty, "vec"):
        return 123
    else:
        return 126

# Extract the AIR type name of an (imm-type T) first operand, or nil.
def xa_be_wasm_imm_type(args):
    if (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type"))):
        return xa_be_wasm_tyname(xa_air_v_op_arg1(head(args)))
    else:
        return None

# Look up a callable function's record (idx param-air-types ret-air-types var-results-p) by AIR name.
def xa_be_wasm_fn_info(name, mc):
    return mc.get("fns").get(name)

# Allocate (or reuse) the table slot of the closure thunk for function `name`, returning (slot . mc).
def xa_be_wasm_thunk_slot(name, mc):
    hit = mc.get("thunks").get(name)
    if (not (hit is None)):
        return cons(hit, mc)
    elif (xa_be_wasm_fn_info(name, mc) is None):
        raise RuntimeError(("xa-be-wasm: address of unknown function " + str(name)))
    else:
        k = al_wrap((mc.get("nthunk") + 1))
        return cons(
            k,
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    xa_be_wasm_mput("thunk-ord", cons(name, mc.get("thunk-ord")), __th_3)
                            )(xa_be_wasm_mput("thunks", map_put(mc.get("thunks"), name, k), __th_2))
                    )(xa_be_wasm_mput("nthunk", k, __th_1))
            )(mc)
        )

# Resolve a code label (xfn_N / runtime routine label) to its AIR function name, or nil for data labels.
def xa_be_wasm_code_lbl_name(lbl, mc):
    nm = mc.get("lbl2name").get(lbl)
    if (not (nm is None)):
        return nm
    elif (not (xa_be_wasm_fn_info(lbl, mc) is None)):
        return lbl
    else:
        return None

# Spill the given val names to their shadow slots.
def xa_be_wasm_spill(names, fx, acc):
    if (names is None):
        return acc
    else:
        k = fx.get("slots").get(head(names))
        return xa_be_wasm_spill(tail(names), fx, (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_obj_wasm_mem(55, 3, al_wrap((8 * k)), __th_3)
                        )(xa_obj_wasm_local_get(xa_be_wasm_loc(head(names), fx), __th_2))
                )(xa_obj_wasm_local_get(fx.get("tsb"), __th_1))
        )(acc))

# Reload the given val names from their shadow slots (the GC may have moved them).
def xa_be_wasm_reload(names, fx, acc):
    if (names is None):
        return acc
    else:
        k = fx.get("slots").get(head(names))
        return xa_be_wasm_reload(tail(names), fx, (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        xa_obj_wasm_mem(55, 3, al_wrap((8 * k)), __th_6)
                                                )(xa_obj_wasm_i64_const(0, __th_5))
                                        )(xa_obj_wasm_local_get(fx.get("tsb"), __th_4))
                                )(xa_obj_wasm_local_set(xa_be_wasm_loc(head(names), fx), __th_3))
                        )(xa_obj_wasm_mem(41, 3, al_wrap((8 * k)), __th_2))
                )(xa_obj_wasm_local_get(fx.get("tsb"), __th_1))
        )(acc))

# Val names live across the safepoint at (bi, ii).
def xa_be_wasm_across(bi, ii, fx):
    return fx.get("across").get(al_wrap((al_wrap((bi * 100000)) + ii)))

# Store each operand (as an i64 word) into consecutive stage slots starting at frame slot K.
def xa_be_wasm_stage(args, j, fx, mc, acc):
    if (args is None):
        return cons(acc, mc)
    else:
        a0 = xa_obj_wasm_local_get(fx.get("tsb"), acc)
        r = xa_be_wasm_op(head(args), 126, None, fx, mc, a0)
        a1 = xa_obj_wasm_mem(55, 3, al_wrap((8 * al_wrap((fx.get("K") + j)))), head(r))
        return xa_be_wasm_stage(tail(args), al_wrap((j + 1)), fx, tail(r), a1)

# Push the i32 argv pointer of the stage area.
def xa_be_wasm_argv32(fx, acc):
    __th_1 = acc
    __th_2 = xa_obj_wasm_local_get(fx.get("tsb"), __th_1)
    __th_3 = xa_obj_wasm_i32_const(al_wrap((8 * fx.get("K"))), __th_2)
    return xa_obj_wasm_op(106, __th_3)

# Clear expired stage roots after their consumer returns, without disturbing the primary result.
def xa_be_wasm_clear_stage(n, fx, acc):
    if (n <= 0):
        return acc
    else:
        __th_1 = acc
        __th_2 = xa_be_wasm_argv32(fx, __th_1)
        __th_3 = xa_obj_wasm_i32_const(0, __th_2)
        __th_4 = xa_obj_wasm_i32_const(al_wrap((n * 8)), __th_3)
        return xa_obj_wasm_memory_fill(__th_4)

# Store received results: primary (valtype pvt, or none) into dst 0, extras from $mv globals.
def xa_be_wasm_recv(dsts, pvt, fixed_n, fx, acc):
    if (dsts is None):
        if (pvt is None):
            return acc
        else:
            return xa_obj_wasm_drop(acc)
    else:
        a0 = (
            xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, xa_obj_wasm_i64_const(7, acc))
            if (pvt is None)
            else xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), pvt, fx, acc)
        )
        return xa_be_wasm_recv_extra(tail(dsts), 1, fixed_n, fx, a0)

# Receive extra results k.. from $mv_k (guarded by $mvn unless the callee has a fixed result count > k).
def xa_be_wasm_recv_extra(dsts, k, fixed_n, fx, acc):
    if ((dsts is None) or (k > 7)):
        return acc
    else:
        nm = xa_air_v_dst_name(head(dsts))
        a1 = (
            xa_obj_wasm_global_get(xa_be_wasm_g_mv(k), acc)
            if ((not (fixed_n is None)) and (fixed_n > k))
            else (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (
                                                        lambda __th_6:
                                                            (
                                                                lambda __th_7:
                                                                    (lambda __th_8: xa_obj_wasm_end(__th_8))(xa_obj_wasm_i64_const(7, __th_7))
                                                            )(xa_obj_wasm_else(__th_6))
                                                    )(xa_obj_wasm_global_get(xa_be_wasm_g_mv(k), __th_5))
                                            )(xa_obj_wasm_if(126, __th_4))
                                    )(xa_obj_wasm_op(74, __th_3))
                            )(xa_obj_wasm_i32_const(k, __th_2))
                    )(xa_obj_wasm_global_get(xa_be_wasm_g_mvn(), __th_1))
            )(acc)
        )
        return xa_be_wasm_recv_extra(tail(dsts), al_wrap((k + 1)), fixed_n, fx, xa_be_wasm_set(nm, 126, fx, a1))

# Wasm param valtypes of a callable record.
def xa_be_wasm_info_pvts(info):
    return xa_be_wasm_tys_to_vts(nth(1, info), None)

# Map a list of AIR types to valtypes.
def xa_be_wasm_tys_to_vts(tys, acc):
    if (tys is None):
        return reverse(acc)
    else:
        return xa_be_wasm_tys_to_vts(tail(tys), cons(xa_be_wasm_vt(head(tys)), acc))

# Wasm primary result valtype of a callable record (nil when void).
def xa_be_wasm_info_rvt(info):
    rs = nth(2, info)
    if (rs is None):
        return None
    else:
        return xa_be_wasm_vt(head(rs))

# Fixed result count of a callable record (nil when var-results).
def xa_be_wasm_info_nres(info):
    if al_truthy(nth(3, info)):
        return None
    else:
        return xa_list_len(nth(2, info))

# Is runtime routine `nm` called with the variadic (argc, argv) ABI?
def xa_be_wasm_variadic_p(nm, mc):
    info = xa_be_wasm_fn_info(nm, mc)
    return (
        (
            al_bool(al_num_eq(xa_list_len(nth(1, info)), 2))
            if al_truthy(xa_be_a64_rt_variadic_p(nm))
            else None
        )
        if (not (info is None))
        else None
    )

# Emit a non-tail call to callable `nm` with operands `cargs` (variadic runtime ABI staged in frame slots).
# Leaves the primary result on the stack; returns (acc mc pvt info).
def xa_be_wasm_emit_call_core(nm, cargs, fx, mc, acc):
    info = xa_be_wasm_fn_info(nm, mc)
    if (info is None):
        raise RuntimeError(("unsupported on wasm32: call to unknown function " + str(nm)))
    elif al_truthy(xa_be_wasm_variadic_p(nm, mc)):
        r = xa_be_wasm_stage(cargs, 0, fx, mc, acc)
        a1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (lambda __th_4: xa_obj_wasm_call(nth(0, info), __th_4))(xa_obj_wasm_op(173, __th_3))
                        )(xa_be_wasm_argv32(fx, __th_2))
                )(xa_obj_wasm_i64_const(xa_list_len(cargs), __th_1))
        )(head(r))
        return [xa_be_wasm_clear_stage(xa_list_len(cargs), fx, a1), tail(r), xa_be_wasm_info_rvt(info), info]
    else:
        pv = xa_be_wasm_info_pvts(info)
        _ = (
            raise_err(("xa-be-wasm: arity mismatch calling " + (str(nm) + (" from " + str(fx.get("name"))))))
            if (not al_num_eq(xa_list_len(pv), xa_list_len(cargs)))
            else True
        )
        r = xa_be_wasm_ops(cargs, pv, fx, mc, acc)
        return [xa_obj_wasm_call(nth(0, info), head(r)), tail(r), xa_be_wasm_info_rvt(info), info]

# Lower call / call.u / call.rt: spill live vals, call, receive results, reload.
def xa_be_wasm_emit_call(ins, bi, ii, fx, mc, acc):
    args = xa_air_inst_args(ins)
    nm = xa_air_v_callee_name(args)
    sp = xa_be_wasm_safepoint_p(ins)
    xs = (xa_be_wasm_across(bi, ii, fx) if al_truthy(sp) else None)
    a0 = xa_be_wasm_spill(xs, fx, acc)
    cr = xa_be_wasm_emit_call_core(nm, tail(args), fx, mc, a0)
    a1 = xa_be_wasm_recv(xa_air_inst_dsts(ins), nth(2, cr), xa_be_wasm_info_nres(nth(3, cr)), fx, nth(0, cr))
    return cons(xa_be_wasm_reload(xs, fx, a1), nth(1, cr))

# Push the closure-call operands (env, argv, argc, table index) for closure operand `clo` with staged args.
def xa_be_wasm_clo_callee(clo, argc, tail_p, fx, mc, acc):
    r = xa_be_wasm_op(clo, 126, None, fx, mc, acc)
    ta = fx.get("ta")
    a1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            (
                                                                                                lambda __th_12:
                                                                                                    (
                                                                                                        lambda __th_13:
                                                                                                            (
                                                                                                                lambda __th_14:
                                                                                                                    (
                                                                                                                        lambda __th_15:
                                                                                                                            (
                                                                                                                                lambda __th_16:
                                                                                                                                    (
                                                                                                                                        lambda __th_17:
                                                                                                                                            (lambda __th_18: xa_obj_wasm_op(167, __th_18))(xa_obj_wasm_mem(41, 3, 8, __th_17))
                                                                                                                                    )(xa_be_wasm_chk_addr(16, fx, mc, __th_16))
                                                                                                                            )(xa_obj_wasm_op(131, __th_15))
                                                                                                                    )(xa_obj_wasm_i64_const(-8, __th_14))
                                                                                                            )(xa_obj_wasm_local_get(ta, __th_13))
                                                                                                    )(xa_obj_wasm_i32_const(argc, __th_12))
                                                                                            )(xa_be_wasm_clo_argv(tail_p, fx, __th_11))
                                                                                    )(xa_obj_wasm_local_get(ta, __th_10))
                                                                            )(xa_obj_wasm_end(__th_9))
                                                                    )(xa_obj_wasm_unreachable(__th_8))
                                                            )(xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_err_notfn", mc)), __th_7))
                                                    )(xa_obj_wasm_if(64, __th_6))
                                            )(xa_obj_wasm_op(82, __th_5))
                                    )(xa_obj_wasm_i64_const(4, __th_4))
                            )(xa_obj_wasm_op(131, __th_3))
                    )(xa_obj_wasm_i64_const(7, __th_2))
            )(xa_obj_wasm_local_tee(ta, __th_1))
    )(head(r))
    return cons(a1, tail(r))

# Tail calls use a dedicated handoff buffer; ordinary calls retain their counted shadow frame.
def xa_be_wasm_clo_argv(tail_p, fx, acc):
    if al_truthy(tail_p):
        return xa_be_wasm_addr32("rt_wasm_tail_argv", 0, acc)
    else:
        return xa_be_wasm_argv32(fx, acc)

# Lower call.clo / h.mv.call through the uniform closure signature.
def xa_be_wasm_emit_call_clo(ins, bi, ii, fx, mc, acc):
    args = xa_air_inst_args(ins)
    cargs = tail(args)
    xs = xa_be_wasm_across(bi, ii, fx)
    a0 = xa_be_wasm_spill(xs, fx, acc)
    r1 = xa_be_wasm_stage(cargs, 0, fx, mc, a0)
    r2 = xa_be_wasm_clo_callee(head(args), xa_list_len(cargs), None, fx, tail(r1), head(r1))
    a3 = xa_obj_wasm_call_indirect(xa_be_wasm_clo_type(), head(r2))
    a4 = xa_be_wasm_recv(xa_air_inst_dsts(ins), 126, None, fx, xa_be_wasm_clear_stage(xa_list_len(cargs), fx, a3))
    return cons(xa_be_wasm_reload(xs, fx, a4), tail(r2))

# Lower l.alloc: inline bump fast path for constant sizes, rt_alloc otherwise; stores the header.
def xa_be_wasm_emit_alloc(ins, bi, ii, fx, mc, acc):
    args = xa_air_inst_args(ins)
    op_n = nth(0, args)
    op_h = nth(1, args)
    xs = xa_be_wasm_across(bi, ii, fx)
    ta = fx.get("ta")
    tb = fx.get("tb")
    imm_p = (
        al_eq(xa_air_v_op_tag(op_n), sym("imm-i")) and
        (al_bool((xa_air_v_op_arg1(op_n) > 0)) and al_bool((xa_air_v_op_arg1(op_n) <= 536870912)))
    )
    slow_idx = nth(0, xa_be_wasm_fn_info("rt_alloc_slow", mc))
    r0 = (
        (
            lambda sz:
                cons(
                    (
                        lambda __th_1:
                            (
                                lambda __th_2:
                                    (
                                        lambda __th_3:
                                            (
                                                lambda __th_4:
                                                    (
                                                        lambda __th_5:
                                                            (
                                                                lambda __th_6:
                                                                    (
                                                                        lambda __th_7:
                                                                            (
                                                                                lambda __th_8:
                                                                                    (
                                                                                        lambda __th_9:
                                                                                            (
                                                                                                lambda __th_10:
                                                                                                    (
                                                                                                        lambda __th_11:
                                                                                                            (
                                                                                                                lambda __th_12:
                                                                                                                    (
                                                                                                                        lambda __th_13:
                                                                                                                            (
                                                                                                                                lambda __th_14:
                                                                                                                                    (
                                                                                                                                        lambda __th_15:
                                                                                                                                            (
                                                                                                                                                lambda __th_16:
                                                                                                                                                    (
                                                                                                                                                        lambda __th_17:
                                                                                                                                                            (
                                                                                                                                                                lambda __th_18:
                                                                                                                                                                    (lambda __th_19: xa_obj_wasm_end(__th_19))(xa_be_wasm_reload(xs, fx, __th_18))
                                                                                                                                                            )(xa_obj_wasm_call(slow_idx, __th_17))
                                                                                                                                                    )(xa_obj_wasm_i64_const(sz, __th_16))
                                                                                                                                            )(xa_be_wasm_spill(xs, fx, __th_15))
                                                                                                                                    )(xa_obj_wasm_else(__th_14))
                                                                                                                            )(xa_obj_wasm_global_set(xa_be_wasm_g_hp(), __th_13))
                                                                                                                    )(xa_obj_wasm_local_get(ta, __th_12))
                                                                                                            )(xa_obj_wasm_global_get(xa_be_wasm_g_hp(), __th_11))
                                                                                                    )(xa_obj_wasm_if(126, __th_10))
                                                                                            )(xa_obj_wasm_op(113, __th_9))
                                                                                    )(xa_obj_wasm_op(69, __th_8))
                                                                            )(xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), __th_7))
                                                                    )(xa_obj_wasm_op(88, __th_6))
                                                            )(xa_obj_wasm_global_get(xa_be_wasm_g_hl(), __th_5))
                                                    )(xa_obj_wasm_local_tee(ta, __th_4))
                                            )(xa_obj_wasm_op(124, __th_3))
                                    )(xa_obj_wasm_i64_const(sz, __th_2))
                            )(xa_obj_wasm_global_get(xa_be_wasm_g_hp(), __th_1))
                    )(acc),
                    mc
                )
        )(xa_be_wasm_align(xa_air_v_op_arg1(op_n), 8))
        if al_truthy(imm_p)
        else (
            lambda a1:
                (
                    lambda r:
                        cons(
                            xa_be_wasm_reload(xs, fx, xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_alloc", mc)), head(r))),
                            tail(r)
                        )
                )(xa_be_wasm_op(op_n, 126, None, fx, mc, a1))
        )(xa_be_wasm_spill(xs, fx, acc))
    )
    a2 = (
        lambda __th_1:
            (lambda __th_2: xa_obj_wasm_op(167, __th_2))(xa_obj_wasm_local_tee(tb, __th_1))
    )(head(r0))
    r3 = xa_be_wasm_op(op_h, 126, None, fx, tail(r0), a2)
    a4 = (
        lambda __th_1:
            (lambda __th_2: xa_obj_wasm_local_get(tb, __th_2))(xa_obj_wasm_mem(55, 3, 0, __th_1))
    )(head(r3))
    return cons(xa_be_wasm_set(xa_air_v_dst_name(head(xa_air_inst_dsts(ins))), 126, fx, a4), tail(r3))

# Lower l.alloc.fill N HDR v: allocate through rt_alloc, store the header, then fill and barrier via rt_wasm_alloc_fill.
def xa_be_wasm_emit_alloc_fill(ins, bi, ii, fx, mc, acc):
    args = xa_air_inst_args(ins)
    op_n = nth(0, args)
    op_h = nth(1, args)
    op_v = nth(2, args)
    xs = xa_be_wasm_across(bi, ii, fx)
    tb = fx.get("tb")
    vfill = (
        xa_be_wasm_val_p(xa_air_v_op_arg1(op_v), fx.get("valtbl"))
        if al_eq(xa_air_v_op_tag(op_v), sym("var"))
        else None
    )
    wbs = (
        16
        if (al_eq(xa_air_v_op_tag(op_h), sym("imm-i")) and al_num_eq((xa_air_v_op_arg1(op_h) % 256), 104))
        else 8
    )
    a1 = xa_be_wasm_spill(xs, fx, acc)
    r1 = xa_be_wasm_op(op_n, 126, None, fx, mc, a1)
    a2 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (lambda __th_4: xa_obj_wasm_op(167, __th_4))(xa_obj_wasm_local_tee(tb, __th_3))
                    )(xa_be_wasm_reload(xs, fx, __th_2))
            )(xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_alloc", mc)), __th_1))
    )(head(r1))
    r2 = xa_be_wasm_op(op_h, 126, None, fx, tail(r1), a2)
    a3 = xa_obj_wasm_local_get(tb, xa_obj_wasm_mem(55, 3, 0, head(r2)))
    r3 = xa_be_wasm_op(op_n, 126, None, fx, tail(r2), a3)
    r4 = xa_be_wasm_op(op_v, 126, vfill, fx, tail(r3), head(r3))
    a5 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    xa_obj_wasm_local_get(tb, __th_4)
                            )(xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_wasm_alloc_fill", tail(r4))), __th_3))
                    )(xa_obj_wasm_i64_const((1 if al_truthy(vfill) else 0), __th_2))
            )(xa_obj_wasm_i64_const(wbs, __th_1))
    )(head(r4))
    return cons(xa_be_wasm_set(xa_air_v_dst_name(head(xa_air_inst_dsts(ins))), 126, fx, a5), tail(r4))

# Lower h.clo.new: static closure for capture-free functions, else rt_alloc_clo + capture stores with barriers.
def xa_be_wasm_emit_clo_new(ins, bi, ii, fx, mc, acc):
    args = xa_air_inst_args(ins)
    fname = xa_air_v_callee_name(args)
    envs = tail(args)
    dname = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)))
    if (envs is None):
        clbl = xa_be_a64_clo_lbl(fname, fx.get("flm"))
        if (clbl is None):
            raise RuntimeError(("unsupported on wasm32: unknown builtin closure " + str(fname)))
        else:
            return cons(xa_be_wasm_set(dname, 126, fx, xa_be_wasm_addr64(clbl, 4, acc)), mc)
    else:
        nenv = xa_list_len(envs)
        h = fx.get("flm").get(fname)
        arity = (0 if (h is None) else nth(2, h))
        tnm = (
            fname
            if ((not (xa_be_wasm_fn_info(fname, mc) is None)) or (h is None))
            else xa_be_wasm_code_lbl_name(nth(0, h), mc)
        )
        sr = xa_be_wasm_thunk_slot((fname if (tnm is None) else tnm), mc)
        xs = xa_be_wasm_across(bi, ii, fx)
        tb = fx.get("tb")
        a1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        (
                                                            lambda __th_7:
                                                                (lambda __th_8: xa_obj_wasm_local_set(tb, __th_8))(xa_be_wasm_reload(xs, fx, __th_7))
                                                        )(xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_alloc_clo", mc)), __th_6))
                                                )(xa_obj_wasm_i64_const(7, __th_5))
                                        )(xa_obj_wasm_i64_const(nenv, __th_4))
                                )(xa_obj_wasm_i64_const(arity, __th_3))
                        )(xa_obj_wasm_i64_const(head(sr), __th_2))
                )(xa_be_wasm_spill(xs, fx, __th_1))
        )(acc)
        r = xa_be_wasm_clo_fill(envs, 0, fx, tail(sr), a1)
        return cons(xa_be_wasm_set(dname, 126, fx, xa_obj_wasm_local_get(tb, head(r))), tail(r))

# Store closure captures at tagged offset 36+8i through the rt_rem_slot barrier.
def xa_be_wasm_clo_fill(envs, i, fx, mc, acc):
    if (envs is None):
        return cons(acc, mc)
    else:
        tb = fx.get("tb")
        a0 = (
            lambda __th_1:
                (lambda __th_2: xa_obj_wasm_op(167, __th_2))(xa_obj_wasm_local_get(tb, __th_1))
        )(acc)
        r = xa_be_wasm_op(head(envs), 126, None, fx, mc, a0)
        a1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        xa_obj_wasm_op(124, __th_4)
                                )(xa_obj_wasm_i64_const(al_wrap((36 + al_wrap((8 * i)))), __th_3))
                        )(xa_obj_wasm_local_get(tb, __th_2))
                )(xa_obj_wasm_mem(55, 3, al_wrap((36 + al_wrap((8 * i)))), __th_1))
        )(head(r))
        r2 = xa_be_wasm_op(head(envs), 126, None, fx, tail(r), a1)
        a2 = xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_rem_slot", mc)), head(r2))
        return xa_be_wasm_clo_fill(tail(envs), al_wrap((i + 1)), fx, tail(r2), a2)

# Push both operands of a binary op converted to valtype vt.
def xa_be_wasm_op2(args, vt, fx, mc, acc):
    r0 = xa_be_wasm_op(nth(0, args), vt, None, fx, mc, acc)
    return xa_be_wasm_op(nth(1, args), vt, None, fx, tail(r0), head(r0))

# Lower a two-operand integer ALU op (i64 opcode, or i32 opcode when the destination is b1), wrapping narrow types.
def xa_be_wasm_alu(ins, op64, op32, fx, mc, acc):
    d = head(xa_air_inst_dsts(ins))
    dn = xa_air_v_dst_name(d)
    dt = xa_be_wasm_tyname(xa_air_v_dst_type(d))
    b1p = al_equal(dt, "b1")
    r = xa_be_wasm_op2(xa_air_inst_args(ins), (127 if al_truthy(b1p) else 126), fx, mc, acc)
    if al_truthy(b1p):
        return cons(xa_be_wasm_set(dn, 127, fx, cons(op32, head(r))), tail(r))
    else:
        return cons(xa_be_wasm_set(dn, 126, fx, xa_be_wasm_wrap(dt, cons(op64, head(r)))), tail(r))

# Operand valtype used for an integer compare (i32 when an operand is a b1 value).
def xa_be_wasm_cmp_vt(args, fx):
    a = nth(0, args)
    b = nth(1, args)
    if ((al_eq(xa_air_v_op_tag(a), sym("var")) and
            al_num_eq(xa_be_wasm_lvt(xa_air_v_op_arg1(a), fx), 127)) or
        (al_eq(xa_air_v_op_tag(b), sym("var")) and
            al_num_eq(xa_be_wasm_lvt(xa_air_v_op_arg1(b), fx), 127))):
        return 127
    else:
        return 126

# Lower an integer compare producing b1.
def xa_be_wasm_cmp(ins, op64, op32, fx, mc, acc):
    args = xa_air_inst_args(ins)
    vt = xa_be_wasm_cmp_vt(args, fx)
    r = xa_be_wasm_op2(args, vt, fx, mc, acc)
    dn = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)))
    return cons(xa_be_wasm_set(dn, 127, fx, cons((op32 if al_num_eq(vt, 127) else op64), head(r))), tail(r))

# Lower l.shl/l.shr/l.sar with the AArch64 kit's narrow-type semantics (pre-extend for right shifts, re-wrap).
def xa_be_wasm_shift(ins, kind, fx, mc, acc):
    args = xa_air_inst_args(ins)
    d = head(xa_air_inst_dsts(ins))
    dt = xa_be_wasm_tyname(xa_air_v_dst_type(d))
    r0 = xa_be_wasm_op(nth(0, args), 126, None, fx, mc, acc)
    zm = xa_be_wasm_zmask(dt)
    a1 = (cons(131, xa_obj_wasm_i64_const(zm, head(r0))) if (al_equal(kind, "shr") and (not (zm is None))) else head(r0))
    r1 = xa_be_wasm_op(nth(1, args), 126, None, fx, tail(r0), a1)
    opc = (134 if al_equal(kind, "shl") else (136 if al_equal(kind, "shr") else 135))
    return cons(
        xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_be_wasm_wrap(dt, cons(opc, head(r1)))),
        tail(r1)
    )

# Lower overflow-checked and carry ops producing (result, flag).
def xa_be_wasm_ovf(ins, kind, fx, mc, acc):
    args = xa_air_inst_args(ins)
    dsts = xa_air_inst_dsts(ins)
    rn = xa_air_v_dst_name(nth(0, dsts))
    fn0 = (xa_air_v_dst_name(nth(1, dsts)) if (xa_list_len(dsts) >= 2) else None)
    ta = fx.get("ta")
    tb = fx.get("tb")
    tc = fx.get("tc")
    r0 = xa_be_wasm_op(nth(0, args), 126, None, fx, mc, acc)
    a0 = xa_obj_wasm_local_set(ta, head(r0))
    r1 = xa_be_wasm_op(nth(1, args), 126, None, fx, tail(r0), a0)
    a1 = xa_obj_wasm_local_set(tb, head(r1))
    a2 = ((
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            (lambda __th_12: xa_obj_wasm_op(83, __th_12))(xa_obj_wasm_i64_const(0, __th_11))
                                                                                    )(xa_obj_wasm_op(131, __th_10))
                                                                            )(xa_obj_wasm_op(133, __th_9))
                                                                    )(xa_obj_wasm_local_get(tb, __th_8))
                                                            )(xa_obj_wasm_local_get(tc, __th_7))
                                                    )(xa_obj_wasm_op(133, __th_6))
                                            )(xa_obj_wasm_local_get(ta, __th_5))
                                    )(xa_obj_wasm_local_tee(tc, __th_4))
                            )(xa_obj_wasm_op(124, __th_3))
                    )(xa_obj_wasm_local_get(tb, __th_2))
            )(xa_obj_wasm_local_get(ta, __th_1))
    )(a1) if al_equal(kind, "add") else ((
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            (
                                                                                                lambda __th_12:
                                                                                                    (lambda __th_13: xa_obj_wasm_op(83, __th_13))(xa_obj_wasm_i64_const(0, __th_12))
                                                                                            )(xa_obj_wasm_op(131, __th_11))
                                                                                    )(xa_obj_wasm_op(133, __th_10))
                                                                            )(xa_obj_wasm_local_get(tc, __th_9))
                                                                    )(xa_obj_wasm_local_get(ta, __th_8))
                                                            )(xa_obj_wasm_op(133, __th_7))
                                                    )(xa_obj_wasm_local_get(tb, __th_6))
                                            )(xa_obj_wasm_local_get(ta, __th_5))
                                    )(xa_obj_wasm_local_set(tc, __th_4))
                            )(xa_obj_wasm_op(125, __th_3))
                    )(xa_obj_wasm_local_get(tb, __th_2))
            )(xa_obj_wasm_local_get(ta, __th_1))
    )(a1) if al_equal(kind, "sub") else ((
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (lambda __th_6: xa_obj_wasm_op(84, __th_6))(xa_obj_wasm_local_get(ta, __th_5))
                                    )(xa_obj_wasm_local_tee(tc, __th_4))
                            )(xa_obj_wasm_op(124, __th_3))
                    )(xa_obj_wasm_local_get(tb, __th_2))
            )(xa_obj_wasm_local_get(ta, __th_1))
    )(a1) if al_equal(kind, "addc") else ((
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (lambda __th_7: xa_obj_wasm_op(84, __th_7))(xa_obj_wasm_local_get(tb, __th_6))
                                            )(xa_obj_wasm_local_get(ta, __th_5))
                                    )(xa_obj_wasm_local_set(tc, __th_4))
                            )(xa_obj_wasm_op(125, __th_3))
                    )(xa_obj_wasm_local_get(tb, __th_2))
            )(xa_obj_wasm_local_get(ta, __th_1))
    )(a1) if al_equal(kind, "subc") else (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            (
                                                                                                lambda __th_12:
                                                                                                    (
                                                                                                        lambda __th_13:
                                                                                                            (
                                                                                                                lambda __th_14:
                                                                                                                    (
                                                                                                                        lambda __th_15:
                                                                                                                            (
                                                                                                                                lambda __th_16:
                                                                                                                                    (
                                                                                                                                        lambda __th_17:
                                                                                                                                            (
                                                                                                                                                lambda __th_18:
                                                                                                                                                    (
                                                                                                                                                        lambda __th_19:
                                                                                                                                                            (
                                                                                                                                                                lambda __th_20:
                                                                                                                                                                    (
                                                                                                                                                                        lambda __th_21:
                                                                                                                                                                            (
                                                                                                                                                                                lambda __th_22:
                                                                                                                                                                                    (
                                                                                                                                                                                        lambda __th_23:
                                                                                                                                                                                            (lambda __th_24: xa_obj_wasm_end(__th_24))(xa_obj_wasm_end(__th_23))
                                                                                                                                                                                    )(xa_obj_wasm_op(82, __th_22))
                                                                                                                                                                            )(xa_obj_wasm_local_get(tb, __th_21))
                                                                                                                                                                    )(xa_obj_wasm_op(127, __th_20))
                                                                                                                                                            )(xa_obj_wasm_local_get(ta, __th_19))
                                                                                                                                                    )(xa_obj_wasm_local_get(tc, __th_18))
                                                                                                                                            )(xa_obj_wasm_else(__th_17))
                                                                                                                                    )(xa_obj_wasm_op(81, __th_16))
                                                                                                                            )(xa_obj_wasm_i64_const(-9223372036854775808, __th_15))
                                                                                                                    )(xa_obj_wasm_local_get(tb, __th_14))
                                                                                                            )(xa_obj_wasm_if(127, __th_13))
                                                                                                    )(xa_obj_wasm_op(81, __th_12))
                                                                                            )(xa_obj_wasm_i64_const(-1, __th_11))
                                                                                    )(xa_obj_wasm_local_get(ta, __th_10))
                                                                            )(xa_obj_wasm_else(__th_9))
                                                                    )(xa_obj_wasm_i32_const(0, __th_8))
                                                            )(xa_obj_wasm_if(127, __th_7))
                                                    )(xa_obj_wasm_op(80, __th_6))
                                            )(xa_obj_wasm_local_get(ta, __th_5))
                                    )(xa_obj_wasm_local_set(tc, __th_4))
                            )(xa_obj_wasm_op(126, __th_3))
                    )(xa_obj_wasm_local_get(tb, __th_2))
            )(xa_obj_wasm_local_get(ta, __th_1))
    )(a1)))))
    a3 = (xa_obj_wasm_drop(a2) if (fn0 is None) else xa_be_wasm_set(fn0, 127, fx, a2))
    a4 = xa_be_wasm_set(rn, 126, fx, xa_obj_wasm_local_get(tc, a3))
    return cons(a4, tail(r1))

# Lower l.sdiv/l.udiv/l.srem/l.urem with div0 trap and MIN/-1 -> MIN (rem 0) semantics.
def xa_be_wasm_divrem(ins, kind, fx, mc, acc):
    args = xa_air_inst_args(ins)
    d = head(xa_air_inst_dsts(ins))
    dt = xa_be_wasm_tyname(xa_air_v_dst_type(d))
    zm = xa_be_wasm_zmask(dt)
    unsigned = (al_equal(kind, "udiv") or al_equal(kind, "urem"))
    ta = fx.get("ta")
    tb = fx.get("tb")
    r0 = xa_be_wasm_op(nth(0, args), 126, None, fx, mc, acc)
    a0 = xa_obj_wasm_local_set(
        ta,
        (
            cons(131, xa_obj_wasm_i64_const(zm, head(r0)))
            if (al_truthy(unsigned) and al_truthy(zm))
            else head(r0)
        )
    )
    r1 = xa_be_wasm_op(nth(1, args), 126, None, fx, tail(r0), a0)
    a1 = xa_obj_wasm_local_set(
        tb,
        (
            cons(131, xa_obj_wasm_i64_const(zm, head(r1)))
            if (al_truthy(unsigned) and al_truthy(zm))
            else head(r1)
        )
    )
    a2 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (lambda __th_6: xa_obj_wasm_end(__th_6))(xa_obj_wasm_unreachable(__th_5))
                                    )(xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_div_zero", mc)), __th_4))
                            )(xa_obj_wasm_if(64, __th_3))
                    )(xa_obj_wasm_op(80, __th_2))
            )(xa_obj_wasm_local_get(tb, __th_1))
    )(a1)
    a3 = ((
        lambda __th_1:
            (
                lambda __th_2:
                    (lambda __th_3: xa_obj_wasm_op(128, __th_3))(xa_obj_wasm_local_get(tb, __th_2))
            )(xa_obj_wasm_local_get(ta, __th_1))
    )(a2) if al_equal(kind, "udiv") else ((
        lambda __th_1:
            (
                lambda __th_2:
                    (lambda __th_3: xa_obj_wasm_op(130, __th_3))(xa_obj_wasm_local_get(tb, __th_2))
            )(xa_obj_wasm_local_get(ta, __th_1))
    )(a2) if al_equal(kind, "urem") else (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            (
                                                                                                lambda __th_12:
                                                                                                    (
                                                                                                        lambda __th_13:
                                                                                                            xa_obj_wasm_end(__th_13)
                                                                                                    )(xa_obj_wasm_op((127 if al_equal(kind, "sdiv") else 129), __th_12))
                                                                                            )(xa_obj_wasm_local_get(tb, __th_11))
                                                                                    )(xa_obj_wasm_local_get(ta, __th_10))
                                                                            )(xa_obj_wasm_else(__th_9))
                                                                    )(xa_be_wasm_sdiv_m1_fix(kind, __th_8))
                                                            )(xa_obj_wasm_op(125, __th_7))
                                                    )(xa_obj_wasm_local_get(ta, __th_6))
                                            )(xa_obj_wasm_i64_const(0, __th_5))
                                    )(xa_obj_wasm_if(126, __th_4))
                            )(xa_obj_wasm_op(81, __th_3))
                    )(xa_obj_wasm_i64_const(-1, __th_2))
            )(xa_obj_wasm_local_get(tb, __th_1))
    )(a2)))
    return cons(xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_be_wasm_wrap(dt, a3)), tail(r1))

# For srem by -1 the result is 0: replace the negation result with 0 (sdiv keeps 0 - a, wrapping MIN).
def xa_be_wasm_sdiv_m1_fix(kind, acc):
    if al_equal(kind, "srem"):
        return xa_obj_wasm_i64_const(0, xa_obj_wasm_drop(acc))
    else:
        return acc

# Lower a float binary op on f64 or f32 by destination type.
def xa_be_wasm_fbin(ins, o64, o32, fx, mc, acc):
    d = head(xa_air_inst_dsts(ins))
    f32p = al_equal(xa_be_wasm_tyname(xa_air_v_dst_type(d)), "f32")
    vt = (125 if al_truthy(f32p) else 124)
    r = xa_be_wasm_op2(xa_air_inst_args(ins), vt, fx, mc, acc)
    return cons(
        xa_be_wasm_set(xa_air_v_dst_name(d), vt, fx, cons((o32 if al_truthy(f32p) else o64), head(r))),
        tail(r)
    )

# Lower l.fcmp (pred a b) producing b1, covering ordered and unordered IEEE predicates.
def xa_be_wasm_fcmp(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    has_pred = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")))
    p0 = (string_downcase(xa_air_v_op_arg1(head(args))) if al_truthy(has_pred) else "eq")
    pred = ("eq" if al_equal(p0, "==") else ("une" if al_equal(p0, "!=") else ("olt" if al_equal(p0, "<") else ("ole" if al_equal(p0, "<=") else ("ogt" if al_equal(p0, ">") else ("oge" if al_equal(p0, ">=") else p0))))))
    rem = (tail(args) if al_truthy(has_pred) else args)
    f32p = (
        al_equal(xa_be_wasm_opty(nth(0, rem), fx), "f32") or
        al_equal(xa_be_wasm_opty(nth(1, rem), fx), "f32")
    )
    vt = (125 if al_truthy(f32p) else 124)
    tf = (fx.get("tg") if al_truthy(f32p) else fx.get("tf"))
    tf2 = (fx.get("tg2") if al_truthy(f32p) else fx.get("tf2"))
    r0 = xa_be_wasm_op(nth(0, rem), vt, None, fx, mc, acc)
    a0 = xa_obj_wasm_local_set(tf, head(r0))
    r1 = xa_be_wasm_op(nth(1, rem), vt, None, fx, tail(r0), a0)
    a1 = xa_obj_wasm_local_set(tf2, head(r1))
    o = (-6 if al_truthy(f32p) else 0)
    ab = xa_obj_wasm_local_get(tf2, xa_obj_wasm_local_get(tf, None))
    a2 = (xa_be_wasm_acc_append(cons((97 + o), ab), a1) if (al_equal(pred, "eq") or al_equal(pred, "oeq")) else (xa_be_wasm_acc_append(cons((98 + o), ab), a1) if (al_equal(pred, "ne") or al_equal(pred, "une")) else (xa_be_wasm_acc_append(cons((99 + o), ab), a1) if (al_equal(pred, "lt") or al_equal(pred, "olt")) else (xa_be_wasm_acc_append(cons((100 + o), ab), a1) if (al_equal(pred, "gt") or al_equal(pred, "ogt")) else (xa_be_wasm_acc_append(cons((101 + o), ab), a1) if (al_equal(pred, "le") or al_equal(pred, "ole")) else (xa_be_wasm_acc_append(cons((102 + o), ab), a1) if (al_equal(pred, "ge") or al_equal(pred, "oge")) else (xa_be_wasm_acc_append(cons(69, cons((102 + o), ab)), a1) if al_equal(pred, "ult") else (xa_be_wasm_acc_append(cons(69, cons((100 + o), ab)), a1) if al_equal(pred, "ule") else (xa_be_wasm_acc_append(cons(69, cons((101 + o), ab)), a1) if al_equal(pred, "ugt") else (xa_be_wasm_acc_append(cons(69, cons((99 + o), ab)), a1) if al_equal(pred, "uge") else ((
        lambda ord:
            (
                lambda one:
                    (xa_be_wasm_acc_append(ord, a1) if al_equal(pred, "ord") else (xa_be_wasm_acc_append(cons(69, ord), a1) if al_equal(pred, "uno") else (xa_be_wasm_acc_append(one, a1) if al_equal(pred, "one") else xa_be_wasm_acc_append(cons(69, one), a1))))
            )((
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                (
                                                    lambda __th_5:
                                                        (
                                                            lambda __th_6:
                                                                (lambda __th_7: cons(114, __th_7))(cons((100 + o), __th_6))
                                                        )(xa_obj_wasm_local_get(tf2, __th_5))
                                                )(xa_obj_wasm_local_get(tf, __th_4))
                                        )(cons((99 + o), __th_3))
                                )(xa_obj_wasm_local_get(tf2, __th_2))
                        )(xa_obj_wasm_local_get(tf, __th_1))
                )(None))
    )((
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        (lambda __th_7: cons(113, __th_7))(cons((97 + o), __th_6))
                                                )(xa_obj_wasm_local_get(tf2, __th_5))
                                        )(xa_obj_wasm_local_get(tf2, __th_4))
                                )(cons((97 + o), __th_3))
                        )(xa_obj_wasm_local_get(tf, __th_2))
                )(xa_obj_wasm_local_get(tf, __th_1))
        )(None)) if (al_equal(pred, "ord") or
        al_equal(pred, "uno") or
        al_equal(pred, "ueq") or
        al_equal(pred, "one")) else raise_err(("unsupported on wasm32: fcmp predicate " + pred)))))))))))))
    return cons(xa_be_wasm_set(xa_air_v_dst_name(head(xa_air_inst_dsts(ins))), 127, fx, a2), tail(r1))

# AIR type name of an operand (vars from the value table, immediates by tag).
def xa_be_wasm_opty(op, fx):
    if al_eq(xa_air_v_op_tag(op), sym("var")):
        return xa_be_wasm_vty(xa_air_v_op_arg1(op), fx.get("valtbl"))
    else:
        return xa_be_wasm_tyname(xa_air_v_op_type(op, None))

# Lower a unary op that calls a one-argument wasm runtime helper with i64 operand and result.
def xa_be_wasm_unary_call(ins, helper, fx, mc, acc):
    r = xa_be_wasm_op(head(xa_air_inst_args(ins)), 126, None, fx, mc, acc)
    d = head(xa_air_inst_dsts(ins))
    return cons(
        xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info(helper, mc)), head(r))),
        tail(r)
    )

# Lower a plain move-like op (val.bits, ptr<->i64, refine, fix.word with tag0) into the destination.
def xa_be_wasm_move(ins, fx, mc, acc):
    d = head(xa_air_inst_dsts(ins))
    dn = xa_air_v_dst_name(d)
    vt = xa_be_wasm_lvt(dn, fx)
    r = xa_be_wasm_op(head(xa_air_inst_args(ins)), vt, None, fx, mc, acc)
    return cons(xa_be_wasm_set(dn, vt, fx, head(r)), tail(r))

# Lower l.load family: (type T) base off.
def xa_be_wasm_emit_load(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    rest = (args if (ty is None) else tail(args))
    d = head(xa_air_inst_dsts(ins))
    mty = (xa_be_wasm_tyname(xa_air_v_dst_type(d)) if (ty is None) else ty)
    r = xa_be_wasm_addr(nth(0, rest), (nth(1, rest) if pairp(tail(rest)) else [sym("imm-i"), 0]), xa_be_wasm_mem_width(mty), fx, mc, acc)
    return cons(
        xa_be_wasm_set(xa_air_v_dst_name(d), xa_be_wasm_mem_vt(mty), fx, xa_be_wasm_load_ty(mty, head(r))),
        tail(r)
    )

# Lower l.store family: (type T) base off val.
def xa_be_wasm_emit_store(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    rest = (args if (ty is None) else tail(args))
    vop = nth(2, rest)
    mty = (xa_be_wasm_opty(vop, fx) if (ty is None) else ty)
    r0 = xa_be_wasm_addr(nth(0, rest), nth(1, rest), xa_be_wasm_mem_width(mty), fx, mc, acc)
    r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0))
    return cons(xa_be_wasm_store_ty(mty, head(r1)), tail(r1))

# Lower l.loadx: (type T) base idx scale off.
def xa_be_wasm_emit_loadx(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    rest = (args if (ty is None) else tail(args))
    d = head(xa_air_inst_dsts(ins))
    mty = (xa_be_wasm_tyname(xa_air_v_dst_type(d)) if (ty is None) else ty)
    off = (nth(3, rest) if (xa_list_len(rest) >= 4) else [sym("imm-i"), 0])
    r = xa_be_wasm_addrx(nth(0, rest), nth(1, rest), nth(2, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc)
    return cons(
        xa_be_wasm_set(xa_air_v_dst_name(d), xa_be_wasm_mem_vt(mty), fx, xa_be_wasm_load_ty(mty, head(r))),
        tail(r)
    )

# Lower l.storex: (type T) base idx scale off val.
def xa_be_wasm_emit_storex(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    rest = (args if (ty is None) else tail(args))
    n = xa_list_len(rest)
    vop = nth(al_wrap((n - 1)), rest)
    off = (nth(3, rest) if (n >= 5) else [sym("imm-i"), 0])
    mty = (xa_be_wasm_opty(vop, fx) if (ty is None) else ty)
    r0 = xa_be_wasm_addrx(nth(0, rest), nth(1, rest), nth(2, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc)
    r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0))
    return cons(xa_be_wasm_store_ty(mty, head(r1)), tail(r1))

# Lower l.store.wb obj off v: plain store followed by the rt_rem_slot generational/arena barrier.
def xa_be_wasm_emit_store_wb(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    obj = nth(0, args)
    off = nth(1, args)
    v = nth(2, args)
    r0 = xa_be_wasm_addr(obj, off, 8, fx, mc, acc)
    r1 = xa_be_wasm_op(v, 126, None, fx, tail(r0), head(r0))
    a2 = xa_obj_wasm_mem(55, 3, 0, head(r1))
    r3 = xa_be_wasm_op(obj, 126, None, fx, tail(r1), a2)
    r4 = xa_be_wasm_op(off, 126, None, fx, tail(r3), head(r3))
    r5 = xa_be_wasm_op(v, 126, None, fx, tail(r4), cons(124, head(r4)))
    return cons(xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_rem_slot", mc)), head(r5)), tail(r5))

# Push the i32 address of a TC slot (+ optional index*8, bounds-checked when dynamic).
def xa_be_wasm_tc_addr(sname, idx, fx, mc, acc):
    sinfo = xa_air_tc_slot_info(sname)
    _ = (
        raise_err(("unsupported on wasm32: unknown TC slot " + str(sname)))
        if (sinfo is None)
        else True
    )
    off = (xa_be_wasm_tc_base() + nth(0, sinfo))
    if (idx is None):
        return cons(xa_obj_wasm_i32_const(off, acc), mc)
    elif al_eq(xa_air_v_op_tag(idx), sym("imm-i")):
        return cons(xa_obj_wasm_i32_const((off + (8 * xa_air_v_op_arg1(idx))), acc), mc)
    else:
        r = xa_be_wasm_op(idx, 126, None, fx, mc, xa_obj_wasm_i64_const(off, acc))
        return cons(
            xa_be_wasm_chk_addr(8, fx, tail(r), cons(124, cons(134, xa_obj_wasm_i64_const(3, head(r))))),
            tail(r)
        )

# Lower l.tc.load: [(type T)] slot [idx].
def xa_be_wasm_emit_tc_load(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    rem = (args if (ty is None) else tail(args))
    d = head(xa_air_inst_dsts(ins))
    mty = ("f64" if al_truthy(xa_air_v_float_type_p(xa_air_v_dst_type(d))) else "i64")
    r = xa_be_wasm_tc_addr(xa_air_v_tc_slot_name(head(rem)), (nth(1, rem) if pairp(tail(rem)) else None), fx, mc, acc)
    return cons(
        xa_be_wasm_set(xa_air_v_dst_name(d), xa_be_wasm_mem_vt(mty), fx, xa_be_wasm_load_ty(mty, head(r))),
        tail(r)
    )

# Lower l.tc.store: [(type T)] slot [idx] value.
def xa_be_wasm_emit_tc_store(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    rem = (args if (ty is None) else tail(args))
    n = xa_list_len(rem)
    mty0 = ("i64" if (ty is None) else ty)
    mty = ("f64" if al_equal(mty0, "f64") else "i64")
    r0 = xa_be_wasm_tc_addr(xa_air_v_tc_slot_name(head(rem)), (nth(1, rem) if al_num_eq(n, 3) else None), fx, mc, acc)
    r1 = xa_be_wasm_op(nth(al_wrap((n - 1)), rem), xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0))
    return cons(xa_be_wasm_store_ty(mty, head(r1)), tail(r1))

# Lower l.memcpy dst src n / l.memset dst byte n: a non-positive count is a no-op (as on x86-64 and AArch64), and a
# positive count or range outside linear memory raises the recoverable memory fault before memory.copy/fill can trap.
def xa_be_wasm_emit_mem_bulk(ins, copy_p, fx, mc, acc):
    args = xa_air_inst_args(ins)
    tc = fx.get("tc")
    r0 = xa_be_wasm_op(nth(2, args), 126, None, fx, mc, acc)
    a0 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (lambda __th_11: xa_obj_wasm_end(__th_11))(xa_obj_wasm_unreachable(__th_10))
                                                                            )(xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_oob_trap", mc), __th_9))
                                                                    )(xa_obj_wasm_if(64, __th_8))
                                                            )(xa_obj_wasm_op(86, __th_7))
                                                    )(xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), __th_6))
                                            )(xa_obj_wasm_local_get(tc, __th_5))
                                    )(xa_obj_wasm_if(64, __th_4))
                            )(xa_obj_wasm_op(85, __th_3))
                    )(xa_obj_wasm_i64_const(0, __th_2))
            )(xa_obj_wasm_local_tee(tc, __th_1))
    )(head(r0))
    r1 = xa_be_wasm_op(nth(0, args), 126, None, fx, tail(r0), a0)
    a1 = xa_be_wasm_chk_range(tc, fx, tail(r1), xa_be_wasm_chk_addr(1, fx, tail(r1), head(r1)))
    r2 = (
        (
            lambda r:
                cons(xa_be_wasm_chk_range(tc, fx, tail(r), xa_be_wasm_chk_addr(1, fx, tail(r), head(r))), tail(r))
        )(xa_be_wasm_op(nth(1, args), 126, None, fx, tail(r1), a1))
        if al_truthy(copy_p)
        else xa_be_wasm_op(nth(1, args), 127, None, fx, tail(r1), a1)
    )
    a3 = (
        lambda __th_1:
            (lambda __th_2: xa_obj_wasm_op(167, __th_2))(xa_obj_wasm_local_get(tc, __th_1))
    )(head(r2))
    a4 = (xa_obj_wasm_memory_copy(a3) if al_truthy(copy_p) else xa_obj_wasm_memory_fill(a3))
    return cons(xa_obj_wasm_end(a4), tail(r2))

# Lower l.cas / l.xadd / l.xchg as plain read-modify-write (wasm32 modules are single-threaded).
def xa_be_wasm_emit_atomic(ins, kind, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    rem = (args if (ty is None) else tail(args))
    dsts = xa_air_inst_dsts(ins)
    mty = (xa_be_wasm_tyname(xa_air_v_dst_type(head(dsts))) if (ty is None) else ty)
    mvt = xa_be_wasm_mem_vt(mty)
    ta = fx.get("ta")
    ti = fx.get("ti")
    tb = fx.get("tb")
    r0 = xa_be_wasm_addr(nth(0, rem), nth(1, rem), xa_be_wasm_mem_width(mty), fx, mc, acc)
    a0 = xa_obj_wasm_local_set(ti, head(r0))
    old_a = xa_be_wasm_load_ty(mty, xa_obj_wasm_local_get(ti, a0))
    a1 = xa_obj_wasm_local_set(tb, xa_be_wasm_conv(mvt, 126, old_a))
    if al_equal(kind, "cas"):
        r1 = xa_be_wasm_op(nth(2, rem), 126, None, fx, tail(r0), xa_obj_wasm_local_get(tb, a1))
        a2 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (lambda __th_4: xa_obj_wasm_local_get(ti, __th_4))(xa_obj_wasm_if(64, __th_3))
                        )(xa_obj_wasm_local_tee(fx.get("ti2"), __th_2))
                )(xa_obj_wasm_op(81, __th_1))
        )(xa_be_wasm_wrap(mty, head(r1)))
        r2 = xa_be_wasm_op(nth(3, rem), mvt, None, fx, tail(r1), a2)
        a3 = (
            lambda __th_1:
                (lambda __th_2: xa_obj_wasm_end(__th_2))(xa_be_wasm_store_ty(mty, __th_1))
        )(head(r2))
        a4 = (
            xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, xa_obj_wasm_local_get(tb, a3))
            if pairp(dsts)
            else a3
        )
        a5 = (
            xa_be_wasm_set(xa_air_v_dst_name(nth(1, dsts)), 127, fx, xa_obj_wasm_local_get(fx.get("ti2"), a4))
            if (xa_list_len(dsts) >= 2)
            else a4
        )
        return cons(a5, tail(r2))
    else:
        a2 = xa_obj_wasm_local_get(ti, a1)
        r1 = xa_be_wasm_op(nth(2, rem), 126, None, fx, tail(r0), (xa_obj_wasm_local_get(tb, a2) if al_equal(kind, "xadd") else a2))
        a3 = (cons(124, head(r1)) if al_equal(kind, "xadd") else head(r1))
        a4 = xa_be_wasm_store_ty(mty, xa_be_wasm_conv(126, mvt, a3))
        a5 = (
            xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, xa_obj_wasm_local_get(tb, a4))
            if pairp(dsts)
            else a4
        )
        return cons(a5, tail(r1))

# Syscall names emulated by `rt_wasm_sys_<name>` routines.
def xa_be_wasm_sys_routine_p(nm):
    return (
        al_equal(nm, "mmap") or
        (
            al_equal(nm, "munmap") or
            (
                al_equal(nm, "write") or
                (
                    al_equal(nm, "read") or
                    (al_equal(nm, "exit_group") or (al_equal(nm, "exit") or al_equal(nm, "clock_gettime")))
                )
            )
        )
    )

# Model the few portable runtime probes with defined single-instance behavior.
def xa_be_wasm_sys_const(nm):
    if (al_equal(nm, "futex") or
        al_equal(nm, "sched_yield") or
        al_equal(nm, "nanosleep") or
        al_equal(nm, "madvise") or
        al_equal(nm, "mprotect") or
        al_equal(nm, "rt_sigaction") or
        al_equal(nm, "rt_sigprocmask") or
        al_equal(nm, "sigaltstack") or
        al_equal(nm, "close") or
        al_equal(nm, "fsync") or
        al_equal(nm, "membarrier") or
        al_equal(nm, "set_robust_list") or
        al_equal(nm, "munlock") or
        al_equal(nm, "mlock")):
        return 0
    elif (al_equal(nm, "getpid") or al_equal(nm, "gettid") or al_equal(nm, "getppid")):
        return 1
    elif (al_equal(nm, "getuid") or
        al_equal(nm, "geteuid") or
        al_equal(nm, "getgid") or
        al_equal(nm, "getegid")):
        return 0
    else:
        return None

# Format a user-facing diagnostic for an unsupported syscall on wasm32.
def xa_be_wasm_unsup_sys_msg(nm, wasi):
    if (al_equal(nm, "openat") or
        al_equal(nm, "open") or
        al_equal(nm, "statx") or
        al_equal(nm, "newfstatat") or
        al_equal(nm, "fstat") or
        al_equal(nm, "stat") or
        al_equal(nm, "lstat") or
        al_equal(nm, "unlinkat") or
        al_equal(nm, "unlink") or
        al_equal(nm, "mkdirat") or
        al_equal(nm, "mkdir") or
        al_equal(nm, "renameat") or
        al_equal(nm, "rename") or
        al_equal(nm, "getdents64") or
        al_equal(nm, "readlinkat") or
        al_equal(nm, "getcwd") or
        al_equal(nm, "ftruncate") or
        al_equal(nm, "lseek")):
        return ("unsupported on " + ("wasm32-wasi" if al_truthy(wasi) else "wasm32") + ": filesystem access (" + ("open" if al_equal(nm, "openat") else ("stat" if al_equal(nm, "statx") else nm)) + ")")
    else:
        return ("unsupported on wasm32: syscall " + nm)

# Lower a supported syscall to emulation or a documented probe result.
def xa_be_wasm_emit_sys(ins, bi, ii, fx, mc, acc):
    args = xa_air_inst_args(ins)
    nm = string_downcase(str(xa_air_v_op_arg1(head(args))))
    dsts = xa_air_inst_dsts(ins)
    rnm = ("rt_wasm_sys_" + nm)
    if (al_truthy(xa_be_wasm_sys_routine_p(nm)) and (not (xa_be_wasm_fn_info(rnm, mc) is None))):
        info = xa_be_wasm_fn_info(rnm, mc)
        np = xa_list_len(nth(1, info))
        cargs = xa_be_wasm_take_pad(tail(args), np, None)
        r = xa_be_wasm_ops(cargs, xa_be_wasm_info_pvts(info), fx, mc, acc)
        a1 = xa_obj_wasm_call(nth(0, info), head(r))
        return cons(
            (
                xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, a1)
                if pairp(dsts)
                else xa_obj_wasm_drop(a1)
            ),
            tail(r)
        )
    else:
        v = xa_be_wasm_sys_const(nm)
        if (v is None):
            raise RuntimeError(xa_be_wasm_unsup_sys_msg(nm, mc.get("wasi")))
        else:
            return cons(
                (
                    xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, xa_obj_wasm_i64_const(v, acc))
                    if pairp(dsts)
                    else acc
                ),
                mc
            )

# Take exactly n operands, padding with (imm-i 0).
def xa_be_wasm_take_pad(xs, n, acc):
    if (n <= 0):
        return reverse(acc)
    elif (xs is None):
        return xa_be_wasm_take_pad(None, al_wrap((n - 1)), cons([sym("imm-i"), 0], acc))
    else:
        return xa_be_wasm_take_pad(tail(xs), al_wrap((n - 1)), cons(head(xs), acc))

# Store nil into every shadow slot not holding a value live across safepoint (bi, ii) (arena-exit scrub).
def xa_be_wasm_scrub(live, fx, acc):
    return xa_be_wasm_scrub_loop(0, fx.get("N"), xa_be_wasm_set_add_list(xa_be_wasm_slot_ids(live, fx, None), {}), fx, acc)

# Map live names to their slot indices.
def xa_be_wasm_slot_ids(names, fx, acc):
    if (names is None):
        return acc
    else:
        return xa_be_wasm_slot_ids(tail(names), fx, cons(fx.get("slots").get(head(names)), acc))

# Scrub loop over slot indices.
def xa_be_wasm_scrub_loop(k, n, keep, fx, acc):
    if (k >= n):
        return acc
    else:
        return xa_be_wasm_scrub_loop(al_wrap((k + 1)), n, keep, fx, (
            acc
            if (not (keep.get(k) is None))
            else (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    xa_obj_wasm_mem(55, 3, al_wrap((8 * k)), __th_3)
                            )(xa_obj_wasm_i64_const(7, __th_2))
                    )(xa_obj_wasm_local_get(fx.get("tsb"), __th_1))
            )(acc)
        ))

# Lower h.arena.exit: scrub dead slots, then rt_arena_exit (one value) or rt_arena_exit_mv (staged values).
def xa_be_wasm_emit_arena_exit(ins, bi, ii, fx, mc, acc):
    args = xa_air_inst_args(ins)
    dsts = xa_air_inst_dsts(ins)
    xs = xa_be_wasm_across(bi, ii, fx)
    a0 = xa_be_wasm_spill(xs, fx, acc)
    if (xa_list_len(dsts) <= 1):
        r = (
            xa_be_wasm_op(head(args), 126, None, fx, mc, a0)
            if pairp(args)
            else cons(xa_obj_wasm_i64_const(7, a0), mc)
        )
        a1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_arena_exit", mc)), __th_4)
                                )(xa_obj_wasm_local_get(fx.get("ta"), __th_3))
                        )(xa_be_wasm_scrub(xs, fx, __th_2))
                )(xa_obj_wasm_local_set(fx.get("ta"), __th_1))
        )(head(r))
        a2 = (
            xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, a1)
            if pairp(dsts)
            else xa_obj_wasm_drop(a1)
        )
        return cons(xa_be_wasm_reload(xs, fx, a2), tail(r))
    else:
        r = xa_be_wasm_stage(args, 0, fx, mc, a0)
        keep = xa_be_wasm_scrub_keep_stage(xs, xa_list_len(args), fx)
        a1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_arena_exit_mv", mc)), __th_2)
                )(xa_be_wasm_scrub_loop(0, fx.get("N"), keep, fx, __th_1))
        )(head(r))
        a2 = xa_be_wasm_clear_stage(xa_list_len(args), fx, xa_be_wasm_unstage(dsts, 0, fx, a1))
        return cons(xa_be_wasm_reload(xs, fx, a2), tail(r))

# Keep-set for multi-value arena exit: live slots plus the staged result slots.
def xa_be_wasm_scrub_keep_stage(live, n, fx):
    return xa_be_wasm_keep_range(fx.get("K"), n, xa_be_wasm_set_add_list(xa_be_wasm_slot_ids(live, fx, None), {}))

# Add slot indices base..base+n-1 to a keep set.
def xa_be_wasm_keep_range(base, n, m):
    if (n <= 0):
        return m
    else:
        return xa_be_wasm_keep_range(al_wrap((base + 1)), al_wrap((n - 1)), map_put(m, base, True))

# Move staged stage-slot values back into destinations.
def xa_be_wasm_unstage(dsts, j, fx, acc):
    if (dsts is None):
        return acc
    else:
        return xa_be_wasm_unstage(tail(dsts), al_wrap((j + 1)), fx, xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_obj_wasm_mem(41, 3, al_wrap((8 * al_wrap((fx.get("K") + j)))), __th_2)
                )(xa_obj_wasm_local_get(fx.get("tsb"), __th_1))
        )(acc)))

# Lower conversion/bit ops with a single operand.
def xa_be_wasm_emit_unary(ins, op, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    src = (head(args) if (ty is None) else nth(1, args))
    d = head(xa_air_inst_dsts(ins))
    dn = xa_air_v_dst_name(d)
    dt = xa_be_wasm_tyname(xa_air_v_dst_type(d))
    sty = xa_be_wasm_opty(src, fx)
    if al_equal(op, "l.zext"):
        if al_equal(sty, "b1"):
            r = xa_be_wasm_op(src, 127, None, fx, mc, acc)
            return cons(xa_be_wasm_set(dn, 126, fx, cons(173, head(r))), tail(r))
        else:
            r = xa_be_wasm_op(src, 126, None, fx, mc, acc)
            zm = xa_be_wasm_zmask(sty)
            return cons(
                xa_be_wasm_set(dn, 126, fx, (head(r) if (zm is None) else cons(131, xa_obj_wasm_i64_const(zm, head(r))))),
                tail(r)
            )
    elif al_equal(op, "l.sext"):
        if al_equal(sty, "b1"):
            r = xa_be_wasm_op(src, 127, None, fx, mc, xa_obj_wasm_i64_const(0, acc))
            return cons(xa_be_wasm_set(dn, 126, fx, cons(125, cons(173, head(r)))), tail(r))
        else:
            r = xa_be_wasm_op(src, 126, None, fx, mc, acc)
            return cons(xa_be_wasm_set(dn, 126, fx, xa_be_wasm_wrap(dt, xa_be_wasm_wrap(sty, head(r)))), tail(r))
    elif al_equal(op, "l.trunc"):
        if al_equal(dt, "b1"):
            r = xa_be_wasm_op(src, 126, None, fx, mc, acc)
            return cons(xa_be_wasm_set(dn, 127, fx, cons(113, xa_obj_wasm_i32_const(1, cons(167, head(r))))), tail(r))
        else:
            r = xa_be_wasm_op(src, 126, None, fx, mc, acc)
            return cons(xa_be_wasm_set(dn, 126, fx, xa_be_wasm_wrap(dt, head(r))), tail(r))
    elif al_equal(op, "l.bitcast"):
        svt = xa_be_wasm_vt(sty)
        dvt = xa_be_wasm_vt(dt)
        r = xa_be_wasm_op(src, svt, None, fx, mc, acc)
        a1 = (cons(172, cons(188, head(r))) if (al_num_eq(svt, 125) and al_num_eq(dvt, 126)) else (cons(190, cons(167, head(r))) if (al_num_eq(svt, 126) and al_num_eq(dvt, 125)) else xa_be_wasm_conv(svt, dvt, head(r))))
        a2 = (
            cons(196, a1)
            if (al_num_eq(dvt, 126) and al_equal(dt, "i32") and (not al_num_eq(svt, 125)))
            else a1
        )
        return cons(xa_be_wasm_set(dn, dvt, fx, a2), tail(r))
    elif al_equal(op, "l.not"):
        if al_equal(dt, "b1"):
            r = xa_be_wasm_op(src, 127, None, fx, mc, acc)
            return cons(xa_be_wasm_set(dn, 127, fx, cons(69, head(r))), tail(r))
        else:
            r = xa_be_wasm_op(src, 126, None, fx, mc, acc)
            return cons(
                xa_be_wasm_set(dn, 126, fx, xa_be_wasm_wrap(dt, cons(133, xa_obj_wasm_i64_const(-1, head(r))))),
                tail(r)
            )
    elif al_equal(op, "l.neg"):
        r = xa_be_wasm_op(src, 126, None, fx, mc, xa_obj_wasm_i64_const(0, acc))
        return cons(xa_be_wasm_set(dn, 126, fx, xa_be_wasm_wrap(dt, cons(125, head(r)))), tail(r))
    elif al_equal(op, "l.clz"):
        r = xa_be_wasm_op(src, 126, None, fx, mc, acc)
        return cons(xa_be_wasm_set(dn, 126, fx, cons(121, head(r))), tail(r))
    elif al_equal(op, "l.ctz"):
        r = xa_be_wasm_op(src, 126, None, fx, mc, acc)
        return cons(xa_be_wasm_set(dn, 126, fx, cons(122, head(r))), tail(r))
    elif al_equal(op, "l.popcnt"):
        r = xa_be_wasm_op(src, 126, None, fx, mc, acc)
        zm = xa_be_wasm_zmask(dt)
        a1 = (head(r) if (zm is None) else cons(131, xa_obj_wasm_i64_const(zm, head(r))))
        return cons(xa_be_wasm_set(dn, 126, fx, cons(123, a1)), tail(r))
    elif al_equal(op, "l.bswap"):
        r = xa_be_wasm_op(src, 126, None, fx, mc, acc)
        a1 = xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_wasm_bswap64", mc)), head(r))
        a2 = (cons(194, head(r)) if al_equal(dt, "i8") else (cons(195, cons(135, xa_obj_wasm_i64_const(48, a1))) if al_equal(dt, "i16") else (cons(196, cons(135, xa_obj_wasm_i64_const(32, a1))) if al_equal(dt, "i32") else a1)))
        return cons(xa_be_wasm_set(dn, 126, fx, a2), tail(r))
    elif al_equal(op, "l.fsqrt"):
        f32p = al_equal(dt, "f32")
        r = xa_be_wasm_op(src, (125 if al_truthy(f32p) else 124), None, fx, mc, acc)
        return cons(
            xa_be_wasm_set(dn, (125 if al_truthy(f32p) else 124), fx, cons((145 if al_truthy(f32p) else 159), head(r))),
            tail(r)
        )
    elif al_equal(op, "l.cvt.i64.f64"):
        tf = fx.get("tf")
        r = xa_be_wasm_op(src, 124, None, fx, mc, acc)
        a1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        (
                                                            lambda __th_7:
                                                                (
                                                                    lambda __th_8:
                                                                        (
                                                                            lambda __th_9:
                                                                                (
                                                                                    lambda __th_10:
                                                                                        (
                                                                                            lambda __th_11:
                                                                                                (
                                                                                                    lambda __th_12:
                                                                                                        (
                                                                                                            lambda __th_13:
                                                                                                                (
                                                                                                                    lambda __th_14:
                                                                                                                        (
                                                                                                                            lambda __th_15:
                                                                                                                                (
                                                                                                                                    lambda __th_16:
                                                                                                                                        (lambda __th_17: xa_obj_wasm_end(__th_17))(xa_obj_wasm_i64_const(-9223372036854775808, __th_16))
                                                                                                                                )(xa_obj_wasm_else(__th_15))
                                                                                                                        )(xa_obj_wasm_op(176, __th_14))
                                                                                                                )(xa_obj_wasm_local_get(tf, __th_13))
                                                                                                        )(xa_obj_wasm_if(126, __th_12))
                                                                                                )(xa_obj_wasm_op(113, __th_11))
                                                                                        )(xa_obj_wasm_op(99, __th_10))
                                                                                )(xa_obj_wasm_f64_const_bits(4890909195324358656, __th_9))
                                                                        )(xa_obj_wasm_local_get(tf, __th_8))
                                                                )(xa_obj_wasm_op(113, __th_7))
                                                        )(xa_obj_wasm_op(102, __th_6))
                                                )(xa_obj_wasm_f64_const_bits(-4332462841530417152, __th_5))
                                        )(xa_obj_wasm_local_get(tf, __th_4))
                                )(xa_obj_wasm_op(97, __th_3))
                        )(xa_obj_wasm_local_get(tf, __th_2))
                )(xa_obj_wasm_local_tee(tf, __th_1))
        )(head(r))
        return cons(xa_be_wasm_set(dn, 126, fx, a1), tail(r))
    elif al_equal(op, "l.cvt.f64.i64"):
        f32p = al_equal(dt, "f32")
        r = xa_be_wasm_op(src, 126, None, fx, mc, acc)
        return cons(
            xa_be_wasm_set(dn, (125 if al_truthy(f32p) else 124), fx, cons((180 if al_truthy(f32p) else 185), head(r))),
            tail(r)
        )
    elif al_equal(op, "l.cvt.f32.f64"):
        r = xa_be_wasm_op(src, 124, None, fx, mc, acc)
        return cons(xa_be_wasm_set(dn, 125, fx, cons(182, head(r))), tail(r))
    elif al_equal(op, "l.cvt.f64.f32"):
        r = xa_be_wasm_op(src, 125, None, fx, mc, acc)
        return cons(xa_be_wasm_set(dn, 124, fx, cons(187, head(r))), tail(r))
    else:
        raise RuntimeError(("unsupported on wasm32: " + op))

# Lower l.rotr32 x k (32-bit rotate; sign-extended for i32 destinations, zero-extended otherwise).
def xa_be_wasm_emit_rotr32(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    d = head(xa_air_inst_dsts(ins))
    r0 = xa_be_wasm_op(nth(0, args), 127, None, fx, mc, acc)
    r1 = xa_be_wasm_op(nth(1, args), 127, None, fx, tail(r0), head(r0))
    a2 = cons(
        (172 if al_equal(xa_be_wasm_tyname(xa_air_v_dst_type(d)), "i32") else 173),
        cons(120, head(r1))
    )
    return cons(xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, a2), tail(r1))

# Lower l.select c a b with numeric wasm `select`.
def xa_be_wasm_emit_select(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    d = head(xa_air_inst_dsts(ins))
    dn = xa_air_v_dst_name(d)
    vt = xa_be_wasm_lvt(dn, fx)
    r0 = xa_be_wasm_op(nth(1, args), vt, None, fx, mc, acc)
    r1 = xa_be_wasm_op(nth(2, args), vt, None, fx, tail(r0), head(r0))
    r2 = xa_be_wasm_op(nth(0, args), 127, None, fx, tail(r1), head(r1))
    return cons(xa_be_wasm_set(dn, vt, fx, xa_obj_wasm_select(head(r2))), tail(r2))

# Lower l.fma a b c through the software fused multiply-add helper (f32 via exact f64 product).
def xa_be_wasm_emit_fma(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    d = head(xa_air_inst_dsts(ins))
    f32p = al_equal(xa_be_wasm_tyname(xa_air_v_dst_type(d)), "f32")
    vt = (125 if al_truthy(f32p) else 124)
    r0 = xa_be_wasm_op(nth(0, args), vt, None, fx, mc, acc)
    a0 = (cons(187, head(r0)) if al_truthy(f32p) else head(r0))
    r1 = xa_be_wasm_op(nth(1, args), vt, None, fx, tail(r0), a0)
    a1 = (cons(187, head(r1)) if al_truthy(f32p) else head(r1))
    r2 = xa_be_wasm_op(nth(2, args), vt, None, fx, tail(r1), a1)
    a2 = (cons(187, head(r2)) if al_truthy(f32p) else head(r2))
    a3 = xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_wasm_fma", mc)), a2)
    return cons(
        xa_be_wasm_set(xa_air_v_dst_name(d), vt, fx, (cons(182, a3) if al_truthy(f32p) else a3)),
        tail(r2)
    )

# Lower l.sym.addr: function symbols become closure-thunk table slots, data symbols their linear address.
def xa_be_wasm_emit_sym_addr(ins, fx, mc, acc):
    lbl = str(xa_air_v_op_arg1(head(xa_air_inst_args(ins))))
    dn = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)))
    fnm = xa_be_wasm_code_lbl_name(lbl, mc)
    if (fnm is None):
        return cons(xa_be_wasm_set(dn, 126, fx, xa_be_wasm_addr64(lbl, 0, acc)), mc)
    else:
        sr = xa_be_wasm_thunk_slot(fnm, mc)
        return cons(xa_be_wasm_set(dn, 126, fx, xa_obj_wasm_i64_const(head(sr), acc)), tail(sr))

# Lower a call to the named intrinsic with no operands, storing an i64 result into the first destination.
def xa_be_wasm_emit_nullary_call(ins, nm, pre, fx, mc, acc):
    a1 = xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info(nm, mc)), xa_be_wasm_acc_append(pre, acc))
    dsts = xa_air_inst_dsts(ins)
    return cons(
        (
            xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, a1)
            if pairp(dsts)
            else xa_obj_wasm_drop(a1)
        ),
        mc
    )

# Main per-instruction AIR-L -> wasm lowering dispatcher (every opcode lowered or rejected explicitly).
def xa_be_wasm_lower_inst(ins, bi, ii, fx, mc, acc):
    op = str(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    dsts = xa_air_inst_dsts(ins)
    d0 = (xa_air_v_dst_name(head(dsts)) if pairp(dsts) else None)
    if al_equal(op, "h.const"):
        r = xa_be_wasm_op(head(args), xa_be_wasm_lvt(d0, fx), True, fx, mc, acc)
        return cons(xa_be_wasm_set(d0, xa_be_wasm_lvt(d0, fx), fx, head(r)), tail(r))
    elif al_equal(op, "l.add"):
        return xa_be_wasm_alu(ins, 124, 106, fx, mc, acc)
    elif al_equal(op, "l.sub"):
        return xa_be_wasm_alu(ins, 125, 107, fx, mc, acc)
    elif al_equal(op, "l.mul"):
        return xa_be_wasm_alu(ins, 126, 108, fx, mc, acc)
    elif al_equal(op, "l.and"):
        return xa_be_wasm_alu(ins, 131, 113, fx, mc, acc)
    elif al_equal(op, "l.or"):
        return xa_be_wasm_alu(ins, 132, 114, fx, mc, acc)
    elif al_equal(op, "l.xor"):
        return xa_be_wasm_alu(ins, 133, 115, fx, mc, acc)
    elif al_equal(op, "l.ptr.add"):
        return xa_be_wasm_alu(ins, 124, 106, fx, mc, acc)
    elif al_equal(op, "l.eq"):
        return xa_be_wasm_cmp(ins, 81, 70, fx, mc, acc)
    elif al_equal(op, "l.ne"):
        return xa_be_wasm_cmp(ins, 82, 71, fx, mc, acc)
    elif al_equal(op, "l.lt"):
        return xa_be_wasm_cmp(ins, 83, 72, fx, mc, acc)
    elif al_equal(op, "l.le"):
        return xa_be_wasm_cmp(ins, 87, 76, fx, mc, acc)
    elif al_equal(op, "l.gt"):
        return xa_be_wasm_cmp(ins, 85, 74, fx, mc, acc)
    elif al_equal(op, "l.ge"):
        return xa_be_wasm_cmp(ins, 89, 78, fx, mc, acc)
    elif al_equal(op, "l.ult"):
        return xa_be_wasm_cmp(ins, 84, 73, fx, mc, acc)
    elif al_equal(op, "l.ule"):
        return xa_be_wasm_cmp(ins, 88, 77, fx, mc, acc)
    elif al_equal(op, "l.ugt"):
        return xa_be_wasm_cmp(ins, 86, 75, fx, mc, acc)
    elif al_equal(op, "l.uge"):
        return xa_be_wasm_cmp(ins, 90, 79, fx, mc, acc)
    elif al_equal(op, "l.shl"):
        return xa_be_wasm_shift(ins, "shl", fx, mc, acc)
    elif al_equal(op, "l.shr"):
        return xa_be_wasm_shift(ins, "shr", fx, mc, acc)
    elif al_equal(op, "l.sar"):
        return xa_be_wasm_shift(ins, "sar", fx, mc, acc)
    elif al_equal(op, "l.add.ovf"):
        return xa_be_wasm_ovf(ins, "add", fx, mc, acc)
    elif al_equal(op, "l.sub.ovf"):
        return xa_be_wasm_ovf(ins, "sub", fx, mc, acc)
    elif al_equal(op, "l.mul.ovf"):
        return xa_be_wasm_ovf(ins, "mul", fx, mc, acc)
    elif al_equal(op, "l.add.c"):
        return xa_be_wasm_ovf(ins, "addc", fx, mc, acc)
    elif al_equal(op, "l.sub.c"):
        return xa_be_wasm_ovf(ins, "subc", fx, mc, acc)
    elif al_equal(op, "l.sdiv"):
        return xa_be_wasm_divrem(ins, "sdiv", fx, mc, acc)
    elif al_equal(op, "l.udiv"):
        return xa_be_wasm_divrem(ins, "udiv", fx, mc, acc)
    elif al_equal(op, "l.srem"):
        return xa_be_wasm_divrem(ins, "srem", fx, mc, acc)
    elif al_equal(op, "l.urem"):
        return xa_be_wasm_divrem(ins, "urem", fx, mc, acc)
    elif (al_equal(op, "l.mulh") or al_equal(op, "l.umulh")):
        r = xa_be_wasm_op2(args, 126, fx, mc, acc)
        return cons(
            xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_call(
                nth(0, xa_be_wasm_fn_info(("rt_wasm_mulh" if al_equal(op, "l.mulh") else "rt_wasm_umulh"), mc)),
                head(r)
            )),
            tail(r)
        )
    elif al_equal(op, "l.select"):
        return xa_be_wasm_emit_select(ins, fx, mc, acc)
    elif (al_equal(op, "l.val.bits") or
        al_equal(op, "l.ptr.to.i64") or
        al_equal(op, "l.i64.to.ptr") or
        al_equal(op, "l.val.from.i64") or
        al_equal(op, "h.refine")):
        return xa_be_wasm_move(ins, fx, mc, acc)
    elif al_equal(op, "l.fix.word"):
        if (not (xa_air_v_get_attr(xa_air_inst_attrs(ins), "tag0") is None)):
            return xa_be_wasm_move(ins, fx, mc, acc)
        else:
            r = xa_be_wasm_op(head(args), 126, None, fx, mc, acc)
            return cons(xa_be_wasm_set(d0, 126, fx, cons(131, xa_obj_wasm_i64_const(-8, head(r)))), tail(r))
    elif al_equal(op, "l.tag"):
        r = xa_be_wasm_op(head(args), 126, None, fx, mc, acc)
        return cons(
            xa_be_wasm_set(d0, 126, fx, cons(124, xa_obj_wasm_i64_const(xa_air_v_op_arg1(nth(1, args)), head(r)))),
            tail(r)
        )
    elif al_equal(op, "l.addr"):
        r = xa_be_wasm_op(head(args), 126, None, fx, mc, acc)
        return cons(xa_be_wasm_set(d0, 126, fx, cons(131, xa_obj_wasm_i64_const(-8, head(r)))), tail(r))
    elif (al_equal(op, "l.load") or
        al_equal(op, "l.load.imm") or
        al_equal(op, "l.load.vol") or
        al_equal(op, "l.load.acq") or
        al_equal(op, "l.load.sc")):
        return xa_be_wasm_emit_load(ins, fx, mc, acc)
    elif (al_equal(op, "l.store") or al_equal(op, "l.store.rel") or al_equal(op, "l.store.sc")):
        return xa_be_wasm_emit_store(ins, fx, mc, acc)
    elif al_equal(op, "l.loadx"):
        return xa_be_wasm_emit_loadx(ins, fx, mc, acc)
    elif al_equal(op, "l.storex"):
        return xa_be_wasm_emit_storex(ins, fx, mc, acc)
    elif al_equal(op, "l.store.wb"):
        return xa_be_wasm_emit_store_wb(ins, fx, mc, acc)
    elif al_equal(op, "l.alloc"):
        return xa_be_wasm_emit_alloc(ins, bi, ii, fx, mc, acc)
    elif al_equal(op, "l.alloc.fill"):
        return xa_be_wasm_emit_alloc_fill(ins, bi, ii, fx, mc, acc)
    elif al_equal(op, "l.alloca"):
        off = fx.get("alloca").get(d0)
        return cons(
            xa_be_wasm_set(d0, 126, fx, (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (lambda __th_4: xa_obj_wasm_op(124, __th_4))(xa_obj_wasm_i64_const(off, __th_3))
                            )(xa_obj_wasm_op(173, __th_2))
                    )(xa_obj_wasm_local_get(fx.get("tlow"), __th_1))
            )(acc)),
            mc
        )
    elif al_equal(op, "l.hp.get"):
        return cons(xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_global_get(xa_be_wasm_g_hp(), acc)), mc)
    elif al_equal(op, "l.hl.get"):
        return cons(xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_global_get(xa_be_wasm_g_hl(), acc)), mc)
    elif al_equal(op, "l.fp.get"):
        return cons(xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_global_get(xa_be_wasm_g_fp(), acc)), mc)
    elif al_equal(op, "l.clo.self"):
        return cons(xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_global_get(xa_be_wasm_g_clo(), acc)), mc)
    elif al_equal(op, "l.hp.set"):
        r = xa_be_wasm_op(head(args), 126, None, fx, mc, acc)
        return cons(xa_obj_wasm_global_set(xa_be_wasm_g_hp(), head(r)), tail(r))
    elif al_equal(op, "l.hl.set"):
        r = xa_be_wasm_op(head(args), 126, None, fx, mc, acc)
        return cons(xa_obj_wasm_global_set(xa_be_wasm_g_hl(), head(r)), tail(r))
    elif al_equal(op, "l.sym.addr"):
        return xa_be_wasm_emit_sym_addr(ins, fx, mc, acc)
    elif al_equal(op, "l.tc.load"):
        return xa_be_wasm_emit_tc_load(ins, fx, mc, acc)
    elif al_equal(op, "l.tc.store"):
        return xa_be_wasm_emit_tc_store(ins, fx, mc, acc)
    elif al_equal(op, "l.memcpy"):
        return xa_be_wasm_emit_mem_bulk(ins, True, fx, mc, acc)
    elif al_equal(op, "l.memset"):
        return xa_be_wasm_emit_mem_bulk(ins, None, fx, mc, acc)
    elif al_equal(op, "l.cas"):
        return xa_be_wasm_emit_atomic(ins, "cas", fx, mc, acc)
    elif al_equal(op, "l.xadd"):
        return xa_be_wasm_emit_atomic(ins, "xadd", fx, mc, acc)
    elif al_equal(op, "l.xchg"):
        return xa_be_wasm_emit_atomic(ins, "xchg", fx, mc, acc)
    elif al_equal(op, "l.fadd"):
        return xa_be_wasm_fbin(ins, 160, 146, fx, mc, acc)
    elif al_equal(op, "l.fsub"):
        return xa_be_wasm_fbin(ins, 161, 147, fx, mc, acc)
    elif al_equal(op, "l.fmul"):
        return xa_be_wasm_fbin(ins, 162, 148, fx, mc, acc)
    elif al_equal(op, "l.fdiv"):
        return xa_be_wasm_fbin(ins, 163, 149, fx, mc, acc)
    elif al_equal(op, "l.fma"):
        return xa_be_wasm_emit_fma(ins, fx, mc, acc)
    elif al_equal(op, "l.fcmp"):
        return xa_be_wasm_fcmp(ins, fx, mc, acc)
    elif (al_equal(op, "l.zext") or
        al_equal(op, "l.sext") or
        al_equal(op, "l.trunc") or
        al_equal(op, "l.bitcast") or
        al_equal(op, "l.not") or
        al_equal(op, "l.neg") or
        al_equal(op, "l.clz") or
        al_equal(op, "l.ctz") or
        al_equal(op, "l.popcnt") or
        al_equal(op, "l.bswap") or
        al_equal(op, "l.fsqrt") or
        al_equal(op, "l.cvt.i64.f64") or
        al_equal(op, "l.cvt.f64.i64") or
        al_equal(op, "l.cvt.f32.f64") or
        al_equal(op, "l.cvt.f64.f32")):
        return xa_be_wasm_emit_unary(ins, op, fx, mc, acc)
    elif al_equal(op, "l.rotr32"):
        return xa_be_wasm_emit_rotr32(ins, fx, mc, acc)
    elif al_equal(op, "l.cycles"):
        return xa_be_wasm_emit_nullary_call(ins, "rt_wasm_clock_ns", xa_obj_wasm_i64_const(1, None), fx, mc, acc)
    elif al_equal(op, "l.cpu.has"):
        return cons(xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_i64_const(0, acc)), mc)
    elif (al_equal(op, "l.fence") or
        al_equal(op, "l.spin-hint") or
        al_equal(op, "l.icache.flush") or
        al_equal(op, "v.zeroupper")):
        return cons(acc, mc)
    elif al_equal(op, "l.sys"):
        return xa_be_wasm_emit_sys(ins, bi, ii, fx, mc, acc)
    elif (al_equal(op, "call") or al_equal(op, "call.u") or al_equal(op, "call.rt")):
        return xa_be_wasm_emit_call(ins, bi, ii, fx, mc, acc)
    elif (al_equal(op, "call.clo") or al_equal(op, "h.mv.call")):
        return xa_be_wasm_emit_call_clo(ins, bi, ii, fx, mc, acc)
    elif (al_equal(op, "call.ext") or al_equal(op, "call.ext.raw")):
        return xa_be_wasm_emit_call_ext(ins, bi, ii, fx, mc, acc)
    elif al_equal(op, "h.clo.new"):
        return xa_be_wasm_emit_clo_new(ins, bi, ii, fx, mc, acc)
    elif al_equal(op, "h.arena.enter"):
        xs = xa_be_wasm_across(bi, ii, fx)
        return cons(
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    xa_be_wasm_reload(xs, fx, __th_3)
                            )(xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_arena_enter", mc)), __th_2))
                    )(xa_be_wasm_spill(xs, fx, __th_1))
            )(acc),
            mc
        )
    elif al_equal(op, "h.arena.exit"):
        return xa_be_wasm_emit_arena_exit(ins, bi, ii, fx, mc, acc)
    elif al_equal(op, "v.load"):
        r = xa_be_wasm_addr(nth(1, args), nth(2, args), 16, fx, mc, acc)
        return cons(xa_be_wasm_set(d0, 123, fx, xa_be_wasm_load_ty("vec", head(r))), tail(r))
    elif al_equal(op, "v.store"):
        r0 = xa_be_wasm_addr(nth(1, args), nth(2, args), 16, fx, mc, acc)
        r1 = xa_be_wasm_op(nth(3, args), 123, None, fx, tail(r0), head(r0))
        return cons(xa_be_wasm_store_ty("vec", head(r1)), tail(r1))
    else:
        raise RuntimeError(("unsupported on wasm32: AIR-L op " + op))

# Wasm valtype of an FFI scalar type at the host boundary (i64/u64/int -> i64, f64, f32, else i32).
def xa_be_wasm_ffi_vt(ty):
    s = str(ty)
    if (al_equal(s, "i64") or al_equal(s, "u64") or al_equal(s, "int")):
        return 126
    elif al_equal(s, "f64"):
        return 124
    elif al_equal(s, "f32"):
        return 125
    else:
        return 127

# Lower call.ext / call.ext.raw to a declared extern-c host import (fail closed for any other symbol). The import runs
# inside a host import record, so an export the host re-enters can roll back to this call site and the caller resumes
# on its own shadow frame and arena state even if the host caught a trap of a nested export.
def xa_be_wasm_emit_call_ext(ins, bi, ii, fx, mc, acc):
    args = xa_air_inst_args(ins)
    sym_2 = str(xa_air_v_op_arg1(head(args)))
    imp = mc.get("imports").get(sym_2)
    if (imp is None):
        raise RuntimeError(("unsupported on wasm32: call.ext " + sym_2 + " (only declared extern-c host imports are callable)"))
    else:
        cargs = tail(tail(args))
        pvts = nth(1, imp)
        xs = xa_be_wasm_across(bi, ii, fx)
        a0 = xa_be_wasm_spill(xs, fx, acc)
        r = xa_be_wasm_ext_args(cargs, pvts, fx, mc, a0)
        a1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_host_return", mc), __th_3)
                        )(xa_obj_wasm_call(nth(0, imp), __th_2))
                )(xa_be_wasm_host_enter(fx, mc, __th_1))
        )(head(r))
        rvt = nth(2, imp)
        dsts = xa_air_inst_dsts(ins)
        a2 = ((a1 if (rvt is None) else xa_obj_wasm_drop(a1)) if (dsts is None) else (xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, xa_obj_wasm_i64_const(0, a1)) if (rvt is None) else (xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, cons((172 if al_truthy(nth(3, imp)) else 173), a1)) if al_num_eq(rvt, 127) else xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), rvt, fx, a1))))
        return cons(xa_be_wasm_reload(xs, fx, a2), tail(r))

# Push extern-call arguments converted to their host valtypes (i64 raw words wrap to i32 where needed).
def xa_be_wasm_ext_args(ops, vts, fx, mc, acc):
    if ((ops is None) or (vts is None)):
        return cons(acc, mc)
    else:
        r = xa_be_wasm_op(head(ops), (126 if al_num_eq(head(vts), 127) else head(vts)), None, fx, mc, acc)
        return xa_be_wasm_ext_args(tail(ops), tail(vts), fx, tail(r), (cons(167, head(r)) if al_num_eq(head(vts), 127) else head(r)))

# Push a host import record ({previous record, $fp, arena depth, FFI cleanup head, c-str scratch top, $act}) below
# $ssp, publish it as $imp_rec and clear the in-wasm flag for the host call; the call arguments stay on the operand
# stack. A record that would reach the 64 KiB red zone raises the recoverable Stack overflow error instead.
# rt_wasm_host_return pops the record once the import returns.
def xa_be_wasm_host_enter(fx, mc, acc):
    ta = fx.get("ta")
    __th_1 = acc
    __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_ssp(), __th_1)
    __th_3 = xa_obj_wasm_i64_const(xa_be_wasm_host_rec_size(), __th_2)
    __th_4 = xa_obj_wasm_op(125, __th_3)
    __th_5 = xa_obj_wasm_local_tee(ta, __th_4)
    __th_6 = xa_obj_wasm_i64_const(xa_be_wasm_shadow_soft(), __th_5)
    __th_7 = xa_obj_wasm_op(83, __th_6)
    __th_8 = xa_obj_wasm_if(64, __th_7)
    __th_9 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_sb_stack_err", mc), __th_8)
    __th_10 = xa_obj_wasm_unreachable(__th_9)
    __th_11 = xa_obj_wasm_end(__th_10)
    __th_12 = xa_obj_wasm_local_get(ta, __th_11)
    __th_13 = xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), __th_12)
    __th_14 = xa_obj_wasm_local_get(ta, __th_13)
    __th_15 = xa_obj_wasm_op(167, __th_14)
    __th_16 = xa_obj_wasm_global_get(xa_be_wasm_g_imp_rec(), __th_15)
    __th_17 = xa_obj_wasm_mem(55, 3, 0, __th_16)
    __th_18 = xa_obj_wasm_local_get(ta, __th_17)
    __th_19 = xa_obj_wasm_op(167, __th_18)
    __th_20 = xa_obj_wasm_global_get(xa_be_wasm_g_fp(), __th_19)
    __th_21 = xa_obj_wasm_mem(55, 3, 8, __th_20)
    __th_22 = xa_obj_wasm_local_get(ta, __th_21)
    __th_23 = xa_obj_wasm_op(167, __th_22)
    __th_24 = xa_obj_wasm_i32_const(xa_be_wasm_tc_arena_depth(), __th_23)
    __th_25 = xa_obj_wasm_mem(41, 3, 0, __th_24)
    __th_26 = xa_obj_wasm_mem(55, 3, 16, __th_25)
    __th_27 = xa_obj_wasm_local_get(ta, __th_26)
    __th_28 = xa_obj_wasm_op(167, __th_27)
    __th_29 = xa_obj_wasm_i32_const(xa_be_wasm_tc_ffi_top(), __th_28)
    __th_30 = xa_obj_wasm_mem(41, 3, 0, __th_29)
    __th_31 = xa_obj_wasm_mem(55, 3, 24, __th_30)
    __th_32 = xa_obj_wasm_local_get(ta, __th_31)
    __th_33 = xa_obj_wasm_op(167, __th_32)
    __th_34 = xa_obj_wasm_i32_const(xa_be_wasm_tc_cstr_top(), __th_33)
    __th_35 = xa_obj_wasm_mem(41, 3, 0, __th_34)
    __th_36 = xa_obj_wasm_mem(55, 3, 32, __th_35)
    __th_37 = xa_obj_wasm_local_get(ta, __th_36)
    __th_38 = xa_obj_wasm_op(167, __th_37)
    __th_39 = xa_obj_wasm_global_get(xa_be_wasm_g_act(), __th_38)
    __th_40 = xa_obj_wasm_op(173, __th_39)
    __th_41 = xa_obj_wasm_mem(55, 3, 40, __th_40)
    __th_42 = xa_obj_wasm_local_get(ta, __th_41)
    __th_43 = xa_obj_wasm_global_set(xa_be_wasm_g_imp_rec(), __th_42)
    __th_44 = xa_obj_wasm_i32_const(0, __th_43)
    return xa_obj_wasm_global_set(xa_be_wasm_g_act(), __th_44)

# Emit the frame epilogue (restore $fp and $ssp) when the function owns a shadow frame.
def xa_be_wasm_epi(fx, acc):
    if (not al_truthy(fx.get("framed"))):
        return acc
    else:
        __th_1 = acc
        __th_2 = xa_obj_wasm_local_get(fx.get("tprev"), __th_1)
        __th_3 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), __th_2)
        __th_4 = xa_obj_wasm_local_get(fx.get("tsb"), __th_3)
        __th_5 = xa_obj_wasm_op(173, __th_4)
        __th_6 = xa_obj_wasm_i64_const(al_wrap((8 * al_wrap((fx.get("N") + 2)))), __th_5)
        __th_7 = xa_obj_wasm_op(124, __th_6)
        return xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), __th_7)

# Emit the frame prologue: check the shadow stack, allocate [raw area | N GC slots | N | prev-fp], zero slots, link
# $fp. Ordinary functions must stay above the 64 KiB red zone (rt_sb_stack_err raises the recoverable Stack overflow
# error); noguard runtime routines, the whole fatal-error path among them, may use the red zone down to the shadow
# floor, where rt_wasm_stack_trap reports the overflow without a frame, so reporting it never recurses. The signed
# compare keeps a frame larger than $ssp from wrapping past the check.
def xa_be_wasm_pro(fx, mc, acc):
    if (not al_truthy(fx.get("framed"))):
        return acc
    else:
        n = fx.get("N")
        rb = fx.get("R")
        ta = fx.get("ta")
        tot = al_wrap((al_wrap((8 * al_wrap((n + 2)))) + rb))
        ng = fx.get("noguard")
        lim = (xa_be_wasm_shadow_lo() if al_truthy(ng) else xa_be_wasm_shadow_soft())
        err = xa_be_wasm_fidx(("rt_wasm_stack_trap" if al_truthy(ng) else "rt_sb_stack_err"), mc)
        a0 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        (
                                                            lambda __th_7:
                                                                (
                                                                    lambda __th_8:
                                                                        (
                                                                            lambda __th_9:
                                                                                (
                                                                                    lambda __th_10:
                                                                                        (
                                                                                            lambda __th_11:
                                                                                                (
                                                                                                    lambda __th_12:
                                                                                                        (
                                                                                                            lambda __th_13:
                                                                                                                (
                                                                                                                    lambda __th_14:
                                                                                                                        (
                                                                                                                            lambda __th_15:
                                                                                                                                (
                                                                                                                                    lambda __th_16:
                                                                                                                                        (
                                                                                                                                            lambda __th_17:
                                                                                                                                                (
                                                                                                                                                    lambda __th_18:
                                                                                                                                                        (
                                                                                                                                                            lambda __th_19:
                                                                                                                                                                (
                                                                                                                                                                    lambda __th_20:
                                                                                                                                                                        (
                                                                                                                                                                            lambda __th_21:
                                                                                                                                                                                (
                                                                                                                                                                                    lambda __th_22:
                                                                                                                                                                                        (
                                                                                                                                                                                            lambda __th_23:
                                                                                                                                                                                                (
                                                                                                                                                                                                    lambda __th_24:
                                                                                                                                                                                                        (
                                                                                                                                                                                                            lambda __th_25:
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    lambda __th_26:
                                                                                                                                                                                                                        xa_obj_wasm_mem(55, 3, al_wrap((8 * n)), __th_26)
                                                                                                                                                                                                                )(xa_obj_wasm_i64_const(n, __th_25))
                                                                                                                                                                                                        )(xa_obj_wasm_local_get(fx.get("tsb"), __th_24))
                                                                                                                                                                                                )(xa_obj_wasm_mem(55, 3, al_wrap((8 * al_wrap((n + 1)))), __th_23))
                                                                                                                                                                                        )(xa_obj_wasm_local_get(fx.get("tprev"), __th_22))
                                                                                                                                                                                )(xa_obj_wasm_local_get(fx.get("tsb"), __th_21))
                                                                                                                                                                        )(xa_obj_wasm_local_set(fx.get("tprev"), __th_20))
                                                                                                                                                                )(xa_obj_wasm_global_get(xa_be_wasm_g_fp(), __th_19))
                                                                                                                                                        )(xa_obj_wasm_local_set(fx.get("tsb"), __th_18))
                                                                                                                                                )(xa_obj_wasm_op(167, __th_17))
                                                                                                                                        )(xa_obj_wasm_op(124, __th_16))
                                                                                                                                )(xa_obj_wasm_i64_const(rb, __th_15))
                                                                                                                        )(xa_obj_wasm_local_get(ta, __th_14))
                                                                                                                )(xa_obj_wasm_local_set(fx.get("tlow"), __th_13))
                                                                                                        )(xa_obj_wasm_op(167, __th_12))
                                                                                                )(xa_obj_wasm_local_get(ta, __th_11))
                                                                                        )(xa_obj_wasm_end(__th_10))
                                                                                )(xa_obj_wasm_unreachable(__th_9))
                                                                        )(xa_obj_wasm_call(err, __th_8))
                                                                )(xa_obj_wasm_if(64, __th_7))
                                                        )(xa_obj_wasm_op(83, __th_6))
                                                )(xa_obj_wasm_i64_const(lim, __th_5))
                                        )(xa_obj_wasm_local_tee(ta, __th_4))
                                )(xa_obj_wasm_op(125, __th_3))
                        )(xa_obj_wasm_i64_const(tot, __th_2))
                )(xa_obj_wasm_global_get(xa_be_wasm_g_ssp(), __th_1))
        )(acc)
        a1 = (
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            xa_obj_wasm_memory_fill(__th_4)
                                    )(xa_obj_wasm_i32_const(al_wrap((8 * n)), __th_3))
                            )(xa_obj_wasm_i32_const(0, __th_2))
                    )(xa_obj_wasm_local_get(fx.get("tsb"), __th_1))
            )(a0)
            if (n > 0)
            else a0
        )
        __th_1 = a1
        __th_2 = xa_obj_wasm_local_get(fx.get("tsb"), __th_1)
        __th_3 = xa_obj_wasm_op(173, __th_2)
        __th_4 = xa_obj_wasm_i64_const(al_wrap((8 * al_wrap((n + 1)))), __th_3)
        __th_5 = xa_obj_wasm_op(124, __th_4)
        __th_6 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), __th_5)
        __th_7 = xa_obj_wasm_local_get(ta, __th_6)
        return xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), __th_7)

# Assign block-parameter locals from jump arguments (stack-based parallel copy) and branch to the target.
def xa_be_wasm_edge(bref, bi, d, fx, mc, acc):
    name = xa_air_v_op_arg1(bref)
    eargs = xa_air_v_op_arg2(bref)
    j = fx.get("bidx").get(name)
    params = fx.get("bparams").get(j)
    r = xa_be_wasm_edge_push(eargs, params, fx, mc, acc)
    a1 = xa_be_wasm_edge_pop(reverse(params), fx, head(r))
    nb = fx.get("nb")
    return cons(
        (a1 if (al_num_eq(j, al_wrap((bi + 1))) and al_num_eq(d, 0)) else (xa_obj_wasm_br(al_wrap((al_wrap((al_wrap((j - bi)) - 1)) + d)), a1) if (j > bi) else (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_obj_wasm_br(al_wrap((al_wrap((al_wrap((nb - 1)) - bi)) + d)), __th_3)
                        )(xa_obj_wasm_local_set(fx.get("tpc"), __th_2))
                )(xa_obj_wasm_i32_const(j, __th_1))
        )(a1))),
        tail(r)
    )

# Push edge arguments converted to the target parameters' valtypes.
def xa_be_wasm_edge_push(eargs, params, fx, mc, acc):
    if ((eargs is None) and (params is None)):
        return cons(acc, mc)
    elif ((eargs is None) or (params is None)):
        raise RuntimeError(("xa-be-wasm: block argument count mismatch in " + str(fx.get("name"))))
    else:
        r = xa_be_wasm_op(head(eargs), xa_be_wasm_lvt(head(params), fx), None, fx, mc, acc)
        return xa_be_wasm_edge_push(tail(eargs), tail(params), fx, tail(r), head(r))

# Pop edge values into the target parameter locals (reverse order).
def xa_be_wasm_edge_pop(rparams, fx, acc):
    if (rparams is None):
        return acc
    else:
        return xa_be_wasm_edge_pop(tail(rparams), fx, xa_obj_wasm_local_set(xa_be_wasm_loc(head(rparams), fx), acc))

# Is a block ref a no-argument fallthrough to the next block?
def xa_be_wasm_fall_p(bref, bi, fx):
    return (
        al_bool((xa_air_v_op_arg2(bref) is None)) and
        al_equal(fx.get("bidx").get(xa_air_v_op_arg1(bref)), al_wrap((bi + 1)))
    )

# Lower `ret vals`: primary result, extra results into $mv globals, $mvn, frame pop, return.
def xa_be_wasm_emit_ret(vals, fx, mc, acc):
    res = fx.get("res")
    r0 = (cons(acc, mc) if (res is None) else (cons(xa_be_wasm_conv(126, head(res), xa_obj_wasm_i64_const(7, acc)), mc) if (vals is None) else xa_be_wasm_op(head(vals), head(res), None, fx, mc, acc)))
    r1 = xa_be_wasm_ret_extra((None if (vals is None) else tail(vals)), 1, fx, tail(r0), head(r0))
    cnt = (1 if (vals is None) else xa_list_len(vals))
    return cons(
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (lambda __th_4: xa_obj_wasm_return(__th_4))(xa_be_wasm_epi(fx, __th_3))
                        )(xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), __th_2))
                )(xa_obj_wasm_i32_const(cnt, __th_1))
        )(head(r1)),
        tail(r1)
    )

# Store extra results into $mv_k (as raw 64-bit words).
def xa_be_wasm_ret_extra(vals, k, fx, mc, acc):
    if ((vals is None) or (k > 7)):
        return cons(acc, mc)
    else:
        vt = xa_be_wasm_vt(xa_be_wasm_opty(head(vals), fx))
        r = xa_be_wasm_op(head(vals), (124 if al_num_eq(vt, 124) else 126), None, fx, mc, acc)
        a1 = xa_obj_wasm_global_set(xa_be_wasm_g_mv(k), (cons(189, head(r)) if al_num_eq(vt, 124) else head(r)))
        return xa_be_wasm_ret_extra(tail(vals), al_wrap((k + 1)), fx, tail(r), a1)

# After a non-tail call left a primary result of valtype pvt, convert it to this function's result and return.
def xa_be_wasm_ret_after_call(pvt, fx, acc):
    res = fx.get("res")
    a1 = ((acc if (pvt is None) else xa_obj_wasm_drop(acc)) if (res is None) else (xa_be_wasm_conv(126, head(res), xa_obj_wasm_i64_const(7, acc)) if (pvt is None) else xa_be_wasm_conv(pvt, head(res), acc)))
    __th_1 = a1
    __th_2 = xa_be_wasm_epi(fx, __th_1)
    return xa_obj_wasm_return(__th_2)

# Retguard code for a tailcall attribute list (0 = MV truncation only, nil = none).
def xa_be_wasm_retguard(attrs):
    return xa_be_a64_retguard_code(attrs)

# Lower tailcall / tailcall.u: wasm `return_call` when result types match, else call + return.
def xa_be_wasm_emit_tailcall(tm, fx, mc, acc):
    args = xa_air_term_args(tm)
    nm = xa_air_v_callee_name(args)
    info = xa_be_wasm_fn_info(nm, mc)
    _ = (
        raise_err(("unsupported on wasm32: tail call to unknown function " + str(nm)))
        if (info is None)
        else True
    )
    rvt = xa_be_wasm_info_rvt(info)
    res = fx.get("res")
    same = (
        (al_bool((res is None)) and al_bool((rvt is None))) or
        (pairp(res) and (al_bool((not (rvt is None))) and al_bool(al_num_eq(head(res), rvt))))
    )
    tg = xa_be_wasm_retguard(xa_air_term_attrs(tm))
    if (al_truthy(same) and (tg is None) and (not al_truthy(xa_be_wasm_variadic_p(nm, mc)))):
        r = xa_be_wasm_ops(tail(args), xa_be_wasm_info_pvts(info), fx, mc, acc)
        return cons(xa_obj_wasm_return_call(nth(0, info), xa_be_wasm_epi(fx, head(r))), tail(r))
    else:
        cr = xa_be_wasm_emit_call_core(nm, tail(args), fx, mc, acc)
        return cons(xa_be_wasm_guard_ret(tg, nth(2, cr), fx, nth(1, cr), nth(0, cr)), nth(1, cr))

# Apply an optional return guard to the call result on the stack, then return it.
def xa_be_wasm_guard_ret(tg, pvt, fx, mc, acc):
    if ((tg is None) or (pvt is None)):
        return xa_be_wasm_ret_after_call(pvt, fx, acc)
    else:
        a1 = (
            acc
            if al_num_eq(tg, 0)
            else (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_wasm_retguard", mc)), __th_3)
                            )(xa_obj_wasm_i64_const(tg, __th_2))
                    )(xa_be_wasm_conv(pvt, 126, __th_1))
            )(acc)
        )
        __th_1 = a1
        __th_2 = xa_obj_wasm_i32_const(1, __th_1)
        __th_3 = xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), __th_2)
        return xa_be_wasm_ret_after_call((pvt if al_num_eq(tg, 0) else 126), fx, __th_3)

# Stage a tail-call handoff. The thunk consumes this buffer before the next safepoint.
def xa_be_wasm_stage_tail(args, j, fx, mc, acc):
    if (args is None):
        return cons(acc, mc)
    else:
        a0 = xa_be_wasm_addr32("rt_wasm_tail_argv", (8 * j), acc)
        r = xa_be_wasm_op(head(args), 126, None, fx, mc, a0)
        return xa_be_wasm_stage_tail(tail(args), al_wrap((j + 1)), fx, tail(r), xa_obj_wasm_mem(55, 3, 0, head(r)))

# Lower tailcall.clo: true `return_call_indirect` through the uniform closure ABI, or guarded call + return.
def xa_be_wasm_emit_tailcall_clo(tm, fx, mc, acc):
    args = xa_air_term_args(tm)
    cargs = tail(args)
    tg = xa_be_wasm_retguard(xa_air_term_attrs(tm))
    argc = xa_list_len(cargs)
    tail_p = (al_bool((tg is None)) and (al_bool((argc <= 1024)) and al_equal(fx.get("res"), [126])))
    r1 = (
        xa_be_wasm_stage_tail(cargs, 0, fx, mc, acc)
        if al_truthy(tail_p)
        else xa_be_wasm_stage(cargs, 0, fx, mc, acc)
    )
    r2 = xa_be_wasm_clo_callee(head(args), argc, tail_p, fx, tail(r1), head(r1))
    if al_truthy(tail_p):
        return cons(
            xa_obj_wasm_return_call_indirect(xa_be_wasm_clo_type(), xa_be_wasm_epi(fx, head(r2))),
            tail(r2)
        )
    else:
        return cons(
            xa_be_wasm_guard_ret(tg, 126, fx, tail(r2), xa_obj_wasm_call_indirect(xa_be_wasm_clo_type(), head(r2))),
            tail(r2)
        )

# Map a trap kind to its runtime error routine.
def xa_be_wasm_trap_fn(kind):
    return xa_be_a64_trap_label(kind)

# Lower a block terminator at extra structured-nesting depth d.
def xa_be_wasm_lower_term(tm, bi, d, fx, mc, acc):
    op = str(xa_air_term_op(tm))
    args = xa_air_term_args(tm)
    if al_equal(op, "jump"):
        return xa_be_wasm_edge(head(args), bi, d, fx, mc, acc)
    elif al_equal(op, "br"):
        r0 = xa_be_wasm_op(nth(0, args), 127, None, fx, mc, acc)
        bt = nth(1, args)
        bf = nth(2, args)
        if (al_num_eq(d, 0) and al_truthy(xa_be_wasm_fall_p(bf, bi, fx))):
            r1 = xa_be_wasm_edge(bt, bi, 1, fx, tail(r0), xa_obj_wasm_if(64, head(r0)))
            return cons(xa_obj_wasm_end(head(r1)), tail(r1))
        elif (al_num_eq(d, 0) and al_truthy(xa_be_wasm_fall_p(bt, bi, fx))):
            r1 = xa_be_wasm_edge(bf, bi, 1, fx, tail(r0), xa_obj_wasm_if(64, cons(69, head(r0))))
            return cons(xa_obj_wasm_end(head(r1)), tail(r1))
        else:
            r1 = xa_be_wasm_edge(bt, bi, al_wrap((d + 1)), fx, tail(r0), xa_obj_wasm_if(64, head(r0)))
            r2 = xa_be_wasm_edge(bf, bi, al_wrap((d + 1)), fx, tail(r1), xa_obj_wasm_else(head(r1)))
            return cons(xa_obj_wasm_unreachable(xa_obj_wasm_end(head(r2))), tail(r2))
    elif al_equal(op, "switch"):
        return xa_be_wasm_emit_switch(args, bi, d, fx, mc, acc)
    elif al_equal(op, "ret"):
        return xa_be_wasm_emit_ret(args, fx, mc, acc)
    elif (al_equal(op, "tailcall") or al_equal(op, "tailcall.u")):
        return xa_be_wasm_emit_tailcall(tm, fx, mc, acc)
    elif al_equal(op, "tailcall.rt"):
        return xa_be_wasm_emit_tailcall(tm, fx, mc, acc)
    elif al_equal(op, "tailcall.clo"):
        return xa_be_wasm_emit_tailcall_clo(tm, fx, mc, acc)
    elif al_equal(op, "trap"):
        kind = str(xa_air_v_op_arg1(head(args)))
        if al_equal(kind, "user"):
            targs = tail(args)
            r = xa_be_wasm_stage(targs, 0, fx, mc, acc)
            return cons(
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                (
                                                    lambda __th_5:
                                                        xa_obj_wasm_unreachable(__th_5)
                                                )(xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_b_error", tail(r))), __th_4))
                                        )(xa_obj_wasm_op(173, __th_3))
                                )(xa_be_wasm_argv32(fx, __th_2))
                        )(xa_obj_wasm_i64_const(xa_list_len(targs), __th_1))
                )(head(r)),
                tail(r)
            )
        else:
            fnm = xa_be_wasm_trap_fn(kind)
            info = xa_be_wasm_fn_info(fnm, mc)
            _ = (raise_err(("unsupported on wasm32: trap stub " + fnm)) if (info is None) else True)
            np = xa_list_len(nth(1, info))
            r = xa_be_wasm_ops(xa_be_wasm_take_pad(tail(args), np, None), xa_be_wasm_info_pvts(info), fx, mc, acc)
            a1 = xa_obj_wasm_call(nth(0, info), head(r))
            a2 = (a1 if (xa_be_wasm_info_rvt(info) is None) else xa_obj_wasm_drop(a1))
            return cons(xa_obj_wasm_unreachable(a2), tail(r))
    elif al_equal(op, "unreachable"):
        return cons(
            xa_obj_wasm_unreachable(xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_err_type", mc)), acc)),
            mc
        )
    else:
        raise RuntimeError(("unsupported on wasm32: AIR terminator " + op))

# Lower `switch scrut arm... default` as a compare chain (fixnum keys boxed for val scrutinees).
def xa_be_wasm_emit_switch(args, bi, d, fx, mc, acc):
    scrut = head(args)
    rev_rest = reverse(tail(args))
    dflt = head(rev_rest)
    arms = reverse(tail(rev_rest))
    valp = al_equal(xa_be_wasm_opty(scrut, fx), "val")
    return xa_be_wasm_switch_arms(scrut, valp, arms, dflt, bi, d, fx, mc, acc)

# Emit each switch arm test, then the default edge.
def xa_be_wasm_switch_arms(scrut, valp, arms, dflt, bi, d, fx, mc, acc):
    if (arms is None):
        return xa_be_wasm_edge(dflt, bi, d, fx, mc, acc)
    else:
        arm = head(arms)
        key = xa_air_v_op_arg1(arm)
        bref = xa_air_v_op_arg2(arm)
        r0 = xa_be_wasm_op(scrut, 126, None, fx, mc, acc)
        r1 = (xa_be_wasm_sym_const(key, tail(r0), head(r0)) if stringp(key) else (xa_be_wasm_int_val(key, tail(r0), head(r0)) if al_truthy(valp) else cons(xa_obj_wasm_i64_const(key, head(r0)), tail(r0))))
        r2 = xa_be_wasm_edge(bref, bi, al_wrap((d + 1)), fx, tail(r1), xa_obj_wasm_if(64, cons(81, head(r1))))
        return xa_be_wasm_switch_arms(scrut, valp, tail(arms), dflt, bi, d, fx, tail(r2), xa_obj_wasm_end(head(r2)))

# Ops the lowering dispatcher implements (used by the fail-closed pre-scan).
def xa_be_wasm_op_supported_p(op):
    return (
        al_equal(op, "h.const") or
        (
            al_equal(op, "h.refine") or
            (
                al_equal(op, "h.clo.new") or
                (
                    al_equal(op, "h.arena.enter") or
                    (
                        al_equal(op, "h.arena.exit") or
                        (
                            al_equal(op, "h.mv.call") or
                            (
                                al_equal(op, "call") or
                                (
                                    al_equal(op, "call.u") or
                                    (
                                        al_equal(op, "call.rt") or
                                        (
                                            al_equal(op, "call.clo") or
                                            (
                                                al_equal(op, "call.ext") or
                                                (
                                                    al_equal(op, "call.ext.raw") or
                                                    (
                                                        al_equal(op, "v.load") or
                                                        (
                                                            al_equal(op, "v.store") or
                                                            (
                                                                al_equal(op, "v.zeroupper") or
                                                                (
                                                                    al_bool((al_len(op) >= 2)) and
                                                                    (
                                                                        al_equal(al_sub(op, 0, 2), "l.") and
                                                                        (al_bool((not (xa_air_op_info(op) is None))) and al_bool((not al_equal(op, "l.alloca.dyn"))))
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

# Return an "unsupported on wasm32" message for the first unsupported construct of a function, or nil.
def xa_be_wasm_fn_unsup(fn, mc):
    blks = xa_air_fn_blocks(fn)
    return xa_be_wasm_unsup_blks(blks, 0, xa_air_v_nblks(blks), mc)

# Scan blocks for unsupported constructs.
def xa_be_wasm_unsup_blks(blks, i, n, mc):
    if (i >= n):
        return None
    else:
        b = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(b)
        m1 = xa_be_wasm_unsup_insts(insts, 0, xa_air_v_ninsts(insts), mc)
        if (not (m1 is None)):
            return m1
        else:
            m2 = xa_be_wasm_unsup_term(xa_air_blk_term(b), mc)
            if (not (m2 is None)):
                return m2
            else:
                return xa_be_wasm_unsup_blks(blks, al_wrap((i + 1)), n, mc)

# Format a user-facing reason for calling a native-only runtime routine on wasm32.
def xa_be_wasm_unsup_rt_msg(nm, kind):
    if al_equal(nm, "rt_b_xa_try"):
        return "xa-try"
    else:
        return (kind + " to native-only routine " + str(nm))

# Scan instructions for unsupported constructs.
def xa_be_wasm_unsup_insts(insts, i, n, mc):
    if (i >= n):
        return None
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        m = (("AIR-L op " + op) if (not al_truthy(xa_be_wasm_op_supported_p(op))) else (("native-only call.ext.raw " + str(xa_air_v_op_arg1(head(args)))) if al_equal(op, "call.ext.raw") else ((
            lambda s:
                (
                    lambda imp:
                        (
                            ("undeclared or mismatched host import " + s)
                            if ((imp is None) or
                                (not al_num_eq(xa_air_v_op_arg1(nth(1, args)), 0)) or
                                (not al_num_eq(xa_list_len(tail(tail(args))), xa_list_len(nth(1, imp)))))
                            else None
                        )
                )(mc.get("imports").get(s))
        )(str(xa_air_v_op_arg1(head(args)))) if al_equal(op, "call.ext") else ((
            lambda nm:
                (xa_be_wasm_unsup_rt_msg(nm, "call") if (xa_be_wasm_fn_info(nm, mc) is None) else None)
        )(xa_air_v_callee_name(args)) if (al_equal(op, "call") or al_equal(op, "call.u") or al_equal(op, "call.rt")) else ((
            lambda s:
                (
                    ("address of native-only symbol " + s)
                    if ((xa_be_wasm_code_lbl_name(s, mc) is None) and
                        (not al_truthy(xa_be_wasm_data_lbl_known_p(s, mc))))
                    else None
                )
        )(str(xa_air_v_op_arg1(head(args)))) if al_equal(op, "l.sym.addr") else ((
            ("closure of " + xa_air_v_callee_name(args))
            if (xa_be_a64_clo_lbl(xa_air_v_callee_name(args), mc.get("flm-any")) is None)
            else None
        ) if (al_equal(op, "h.clo.new") and (tail(args) is None)) else None))))))
        if (not (m is None)):
            return m
        else:
            return xa_be_wasm_unsup_insts(insts, al_wrap((i + 1)), n, mc)

# Scan a terminator for unsupported constructs.
def xa_be_wasm_unsup_term(tm, mc):
    if (tm is None):
        return None
    else:
        op = str(xa_air_term_op(tm))
        args = xa_air_term_args(tm)
        if (al_equal(op, "jump") or
            al_equal(op, "br") or
            al_equal(op, "switch") or
            al_equal(op, "ret") or
            al_equal(op, "unreachable") or
            al_equal(op, "tailcall.clo")):
            return None
        elif (al_equal(op, "tailcall") or al_equal(op, "tailcall.u") or al_equal(op, "tailcall.rt")):
            nm = xa_air_v_callee_name(args)
            if (xa_be_wasm_fn_info(nm, mc) is None):
                return xa_be_wasm_unsup_rt_msg(nm, "tail call")
            else:
                return None
        elif al_equal(op, "trap"):
            kind = str(xa_air_v_op_arg1(head(args)))
            if (al_equal(kind, "user") or (not (xa_be_wasm_fn_info(xa_be_wasm_trap_fn(kind), mc) is None))):
                return None
            else:
                return ("trap stub " + xa_be_wasm_trap_fn(kind))
        else:
            return ("AIR terminator " + op)

# Is `s` a data label the image will define (runtime/user data, cmod-interned labels, or wasm pseudo labels)?
def xa_be_wasm_data_lbl_known_p(s, mc):
    return al_bool((not (mc.get("data-lbls").get(s) is None)))

# Assign wasm locals: params first, then block params and instruction destinations, returning (loc lvt next ltypes-rev).
def xa_be_wasm_assign_locals(blks, i, n, loc, lvt, next, lts):
    if (i >= n):
        return [loc, lvt, next, lts]
    else:
        b = xa_air_v_blk_at(blks, i)
        r1 = (
            [loc, lvt, next, lts]
            if al_num_eq(i, 0)
            else xa_be_wasm_assign_params(xa_air_blk_params(b), loc, lvt, next, lts)
        )
        insts = xa_air_blk_insts(b)
        r2 = xa_be_wasm_assign_dsts(insts, 0, xa_air_v_ninsts(insts), nth(0, r1), nth(1, r1), nth(2, r1), nth(3, r1))
        return xa_be_wasm_assign_locals(blks, al_wrap((i + 1)), n, nth(0, r2), nth(1, r2), nth(2, r2), nth(3, r2))

# Assign locals to block parameters.
def xa_be_wasm_assign_params(ps, loc, lvt, next, lts):
    if (ps is None):
        return [loc, lvt, next, lts]
    else:
        nm = xa_air_v_param_name(head(ps))
        vt = xa_be_wasm_vt(xa_air_v_param_type(head(ps)))
        if (not (loc.get(nm) is None)):
            return xa_be_wasm_assign_params(tail(ps), loc, lvt, next, lts)
        else:
            return xa_be_wasm_assign_params(tail(ps), map_put(loc, nm, next), map_put(lvt, nm, vt), al_wrap((next + 1)), cons(vt, lts))

# Assign locals to instruction destinations of a block.
def xa_be_wasm_assign_dsts(insts, i, n, loc, lvt, next, lts):
    if (i >= n):
        return [loc, lvt, next, lts]
    else:
        r = xa_be_wasm_assign_dlist(xa_air_inst_dsts(xa_air_v_inst_at(insts, i)), loc, lvt, next, lts)
        return xa_be_wasm_assign_dsts(insts, al_wrap((i + 1)), n, nth(0, r), nth(1, r), nth(2, r), nth(3, r))

# Assign locals to one destination list.
def xa_be_wasm_assign_dlist(ds, loc, lvt, next, lts):
    if (ds is None):
        return [loc, lvt, next, lts]
    else:
        nm = xa_air_v_dst_name(head(ds))
        vt = xa_be_wasm_vt(xa_air_v_dst_type(head(ds)))
        if (not (loc.get(nm) is None)):
            return xa_be_wasm_assign_dlist(tail(ds), loc, lvt, next, lts)
        else:
            return xa_be_wasm_assign_dlist(tail(ds), map_put(loc, nm, next), map_put(lvt, nm, vt), al_wrap((next + 1)), cons(vt, lts))

# Seed param locals (function params, aliased by the entry block's parameter names).
def xa_be_wasm_seed_params(fps, eps, i, loc, lvt):
    if (fps is None):
        return cons(loc, lvt)
    else:
        vt = xa_be_wasm_vt(xa_air_v_param_type(head(fps)))
        l1 = map_put(loc, xa_air_v_param_name(head(fps)), i)
        v1 = map_put(lvt, xa_air_v_param_name(head(fps)), vt)
        l2 = (map_put(l1, xa_air_v_param_name(head(eps)), i) if pairp(eps) else l1)
        v2 = (map_put(v1, xa_air_v_param_name(head(eps)), vt) if pairp(eps) else v1)
        return xa_be_wasm_seed_params(tail(fps), (tail(eps) if pairp(eps) else None), al_wrap((i + 1)), l2, v2)

# Peak stage-slot need of one instruction.
def xa_be_wasm_inst_stage(ins, mc):
    op = str(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    if (al_equal(op, "call.clo") or al_equal(op, "h.mv.call")):
        return al_wrap((xa_list_len(args) - 1))
    elif (al_equal(op, "call.rt") or al_equal(op, "call") or al_equal(op, "call.u")):
        if al_truthy(xa_be_wasm_variadic_p(xa_air_v_callee_name(args), mc)):
            return al_wrap((xa_list_len(args) - 1))
        else:
            return 0
    elif al_equal(op, "h.arena.exit"):
        if (xa_list_len(xa_air_inst_dsts(ins)) > 1):
            return xa_list_len(args)
        else:
            return 0
    else:
        return 0

# Peak stage-slot need of a terminator.
def xa_be_wasm_term_stage(tm, mc):
    if (tm is None):
        return 0
    else:
        op = str(xa_air_term_op(tm))
        args = xa_air_term_args(tm)
        if al_equal(op, "tailcall.clo"):
            return al_wrap((xa_list_len(args) - 1))
        elif (al_equal(op, "tailcall.rt") or al_equal(op, "tailcall") or al_equal(op, "tailcall.u")):
            if al_truthy(xa_be_wasm_variadic_p(xa_air_v_callee_name(args), mc)):
                return al_wrap((xa_list_len(args) - 1))
            else:
                return 0
        elif (al_equal(op, "trap") and al_equal(str(xa_air_v_op_arg1(head(args))), "user")):
            return al_wrap((xa_list_len(args) - 1))
        else:
            return 0

# Scan a function for stage need, alloca offsets (16-byte aligned), fp.get use and non-tail calls:
# (S R alloca-map fp-p calls-p).
def xa_be_wasm_scan_fn(blks, i, n, mc, s, r, am, fpp, cp):
    if (i >= n):
        return [s, r, am, fpp, cp]
    else:
        b = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(b)
        res = xa_be_wasm_scan_insts(insts, 0, xa_air_v_ninsts(insts), mc, s, r, am, fpp, cp)
        s2 = (
            lambda ts:
                (ts if (ts > nth(0, res)) else nth(0, res))
        )(xa_be_wasm_term_stage(xa_air_blk_term(b), mc))
        return xa_be_wasm_scan_fn(blks, al_wrap((i + 1)), n, mc, s2, nth(1, res), nth(2, res), nth(3, res), nth(4, res))

# True for the AIR ops lowered to a wasm call that keeps the caller's engine frame live while the callee runs
# (direct, runtime, closure and host import calls; tail calls are terminators and reuse the frame).
def xa_be_wasm_call_op_p(op):
    return (
        al_equal(op, "call") or
        (
            al_equal(op, "call.u") or
            (
                al_equal(op, "call.rt") or
                (
                    al_equal(op, "call.clo") or
                    (al_equal(op, "h.mv.call") or (al_equal(op, "call.ext") or al_equal(op, "call.ext.raw")))
                )
            )
        )
    )

# Shadow-stack bytes a function that makes calls reserves for its own engine frame: 10 bytes per wasm param or local
# plus 128, 16-aligned. V8's baseline frames measure about 8.3 bytes per local, so the 960 KiB above the red zone
# holds less recursion than V8's default 984 KiB stack, and deep Alien recursion raises the recoverable Stack overflow
# error before the engine could raise an uncatchable RangeError that skips every export-c cleanup.
def xa_be_wasm_native_reserve(nvars):
    return xa_be_wasm_align(al_wrap((al_wrap((10 * nvars)) + 128)), 16)

# Scan instructions of one block (see xa-be-wasm-scan-fn).
def xa_be_wasm_scan_insts(insts, i, n, mc, s, r, am, fpp, cp):
    if (i >= n):
        return [s, r, am, fpp, cp]
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        st = xa_be_wasm_inst_stage(ins, mc)
        s1 = (st if (st > s) else s)
        alloca_p = al_equal(op, "l.alloca")
        asz = (
            (
                lambda a0:
                    xa_be_wasm_align((xa_air_v_op_arg1(a0) if al_eq(xa_air_v_op_tag(a0), sym("imm-i")) else 8), 16)
            )(head(xa_air_inst_args(ins)))
            if al_truthy(alloca_p)
            else 0
        )
        am1 = (map_put(am, xa_air_v_dst_name(head(xa_air_inst_dsts(ins))), r) if al_truthy(alloca_p) else am)
        return xa_be_wasm_scan_insts(insts, al_wrap((i + 1)), n, mc, s1, al_wrap((r + asz)), am1, (fpp if al_truthy(fpp) else al_equal(op, "l.fp.get")), (cp if al_truthy(cp) else xa_be_wasm_call_op_p(op)))

# Does any block have a backward (or self) edge in block order?
def xa_be_wasm_has_back_p(infos, i, n):
    if (i >= n):
        return None
    elif al_truthy(xa_be_wasm_any_le(nth(0, infos.get(i)), i)):
        return True
    else:
        return xa_be_wasm_has_back_p(infos, al_wrap((i + 1)), n)

# Is any element <= i?
def xa_be_wasm_any_le(xs, i):
    if (xs is None):
        return None
    elif (head(xs) <= i):
        return True
    else:
        return xa_be_wasm_any_le(tail(xs), i)

# Map block index -> parameter names (entry block uses its own parameter names, aliased to function params).
def xa_be_wasm_bparams(blks, i, n, m):
    if (i >= n):
        return m
    else:
        return xa_be_wasm_bparams(blks, al_wrap((i + 1)), n, map_put(m, i, xa_be_wasm_param_names(xa_air_blk_params(xa_air_v_blk_at(blks, i)), None)))

# Build the function context map (locals, liveness, slots, frame layout) for an AIR function.
def xa_be_wasm_mk_fx(fn, dm, flm, rt_p, mc):
    blks = xa_air_fn_blocks(fn)
    nb = xa_air_v_nblks(blks)
    valtbl = xa_air_fn_valtbl(fn)
    fps = xa_air_fn_params(fn)
    np = xa_list_len(fps)
    eps = (xa_air_blk_params(xa_air_v_blk_at(blks, 0)) if (nb > 0) else None)
    sp = xa_be_wasm_seed_params(fps, eps, 0, {}, {})
    al = xa_be_wasm_assign_locals(blks, 0, nb, head(sp), tail(sp), np, None)
    next = nth(2, al)
    cfg = xa_be_wasm_cfg_info(blks, valtbl)
    infos = nth(2, cfg)
    livein = xa_be_wasm_live_fix(infos, {}, nb)
    across = xa_be_wasm_across_all(blks, infos, livein, 0, nb, valtbl, {})
    sl = xa_be_wasm_assign_slots(map_keys(across), across, {}, 0)
    k = tail(sl)
    scan = xa_be_wasm_scan_fn(blks, 0, nb, mc, 0, 0, {}, None, None)
    s = nth(0, scan)
    r = nth(1, scan)
    temps = [126, 126, 126, 124, 124, 125, 125, 127, 127, 127, 127, 127, 126]
    nat = (
        xa_be_wasm_native_reserve(al_wrap((np + al_wrap((xa_list_len(temps) + xa_list_len(nth(3, al)))))))
        if al_truthy(nth(4, scan))
        else 0
    )
    framed = (
        True
        if (al_wrap((k + s)) > 0)
        else (True if (r > 0) else al_or(nth(3, scan), lambda: al_bool((nat > 0))))
    )
    rets = xa_air_fn_rets(fn)
    __th_1 = {}
    __th_2 = xa_be_wasm_mput("name", xa_air_fn_name(fn), __th_1)
    __th_3 = xa_be_wasm_mput("valtbl", valtbl, __th_2)
    __th_4 = xa_be_wasm_mput("loc", nth(0, al), __th_3)
    __th_5 = xa_be_wasm_mput("lvt", nth(1, al), __th_4)
    __th_6 = xa_be_wasm_mput("ltypes", xa_be_wasm_revcat(temps, nth(3, al)), __th_5)
    __th_7 = xa_be_wasm_mput("ta", next, __th_6)
    __th_8 = xa_be_wasm_mput("tb", al_wrap((next + 1)), __th_7)
    __th_9 = xa_be_wasm_mput("tc", al_wrap((next + 2)), __th_8)
    __th_10 = xa_be_wasm_mput("tf", al_wrap((next + 3)), __th_9)
    __th_11 = xa_be_wasm_mput("tf2", al_wrap((next + 4)), __th_10)
    __th_12 = xa_be_wasm_mput("tg", al_wrap((next + 5)), __th_11)
    __th_13 = xa_be_wasm_mput("tg2", al_wrap((next + 6)), __th_12)
    __th_14 = xa_be_wasm_mput("ti", al_wrap((next + 7)), __th_13)
    __th_15 = xa_be_wasm_mput("ti2", al_wrap((next + 8)), __th_14)
    __th_16 = xa_be_wasm_mput("tpc", al_wrap((next + 9)), __th_15)
    __th_17 = xa_be_wasm_mput("tsb", al_wrap((next + 10)), __th_16)
    __th_18 = xa_be_wasm_mput("tlow", al_wrap((next + 11)), __th_17)
    __th_19 = xa_be_wasm_mput("tprev", al_wrap((next + 12)), __th_18)
    __th_20 = xa_be_wasm_mput("slots", head(sl), __th_19)
    __th_21 = xa_be_wasm_mput("K", k, __th_20)
    __th_22 = xa_be_wasm_mput("S", s, __th_21)
    __th_23 = xa_be_wasm_mput("N", al_wrap((k + s)), __th_22)
    __th_24 = xa_be_wasm_mput("R", al_wrap((xa_be_wasm_align(r, 16) + nat)), __th_23)
    __th_25 = xa_be_wasm_mput("alloca", nth(2, scan), __th_24)
    __th_26 = xa_be_wasm_mput("framed", framed, __th_25)
    __th_27 = xa_be_wasm_mput("noguard", xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "noguard"), __th_26)
    __th_28 = xa_be_wasm_mput("across", across, __th_27)
    __th_29 = xa_be_wasm_mput("bidx", nth(1, cfg), __th_28)
    __th_30 = xa_be_wasm_mput("bparams", xa_be_wasm_bparams(blks, 0, nb, {}), __th_29)
    __th_31 = xa_be_wasm_mput("nb", nb, __th_30)
    __th_32 = xa_be_wasm_mput("back", xa_be_wasm_has_back_p(infos, 0, nb), __th_31)
    __th_33 = xa_be_wasm_mput("res", xa_be_wasm_res_vts(rets), __th_32)
    __th_34 = xa_be_wasm_mput("rets", rets, __th_33)
    __th_35 = xa_be_wasm_mput("dm", dm, __th_34)
    __th_36 = xa_be_wasm_mput("flm", flm, __th_35)
    return xa_be_wasm_mput("rt-p", rt_p, __th_36)

# Emit one block's instructions and terminator.
def xa_be_wasm_emit_blk(b, bi, fx, mc, acc):
    insts = xa_air_blk_insts(b)
    r = xa_be_wasm_emit_insts(insts, 0, xa_air_v_ninsts(insts), bi, fx, mc, acc)
    tm = xa_air_blk_term(b)
    if (tm is None):
        return cons(xa_obj_wasm_unreachable(head(r)), tail(r))
    else:
        return xa_be_wasm_lower_term(tm, bi, 0, fx, tail(r), head(r))

# Emit a block's instructions in order.
def xa_be_wasm_emit_insts(insts, i, n, bi, fx, mc, acc):
    if (i >= n):
        return cons(acc, mc)
    else:
        r = xa_be_wasm_lower_inst(xa_air_v_inst_at(insts, i), bi, i, fx, mc, acc)
        return xa_be_wasm_emit_insts(insts, al_wrap((i + 1)), n, bi, fx, tail(r), head(r))

# Emit all blocks in order, closing one structured block label after each.
def xa_be_wasm_emit_blks(blks, i, n, fx, mc, acc):
    if (i >= n):
        return cons(acc, mc)
    else:
        r = xa_be_wasm_emit_blk(xa_air_v_blk_at(blks, i), i, fx, mc, acc)
        a1 = (xa_obj_wasm_end(head(r)) if (i < al_wrap((n - 1))) else head(r))
        return xa_be_wasm_emit_blks(blks, al_wrap((i + 1)), n, fx, tail(r), a1)

# Open k nested void blocks.
def xa_be_wasm_open_blocks(k, acc):
    if (k <= 0):
        return acc
    else:
        return xa_be_wasm_open_blocks(al_wrap((k - 1)), xa_obj_wasm_block(64, acc))

# Ascending list 0..n-1.
def xa_be_wasm_iota(n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_be_wasm_iota(al_wrap((n - 1)), cons(al_wrap((n - 1)), acc))

# Force a collection at the slow allocator boundary when the host enables the test mode.
def xa_be_wasm_alloc_pro(nm, mc, acc):
    if al_equal(nm, "rt_alloc"):
        __th_1 = acc
        __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), __th_1)
        __th_3 = xa_obj_wasm_if(64, __th_2)
        __th_4 = xa_obj_wasm_local_get(0, __th_3)
        __th_5 = xa_obj_wasm_return_call(xa_be_wasm_fidx("rt_alloc_slow", mc), __th_4)
        return xa_obj_wasm_end(__th_5)
    elif al_equal(nm, "rt_b_cons"):
        __th_1 = acc
        __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), __th_1)
        __th_3 = xa_obj_wasm_if(64, __th_2)
        __th_4 = xa_obj_wasm_local_get(0, __th_3)
        __th_5 = xa_obj_wasm_local_get(1, __th_4)
        __th_6 = xa_obj_wasm_return_call(xa_be_wasm_fidx("rt_cons_slow", mc), __th_5)
        return xa_obj_wasm_end(__th_6)
    elif al_equal(nm, "rt_alloc_slow"):
        __th_1 = acc
        __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), __th_1)
        __th_3 = xa_obj_wasm_if(64, __th_2)
        __th_4 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_gc_entry", mc), __th_3)
        __th_5 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress_count(), __th_4)
        __th_6 = xa_obj_wasm_i64_const(1, __th_5)
        __th_7 = xa_obj_wasm_op(124, __th_6)
        __th_8 = xa_obj_wasm_global_set(xa_be_wasm_g_gc_stress_count(), __th_7)
        return xa_obj_wasm_end(__th_8)
    else:
        return acc

# Emit the whole function body (prologue + structured CFG), returning (body-rev . mc).
def xa_be_wasm_emit_body(fn, fx, mc):
    blks = xa_air_fn_blocks(fn)
    nb = fx.get("nb")
    a0 = xa_be_wasm_pro(fx, mc, xa_be_wasm_alloc_pro(xa_air_fn_name(fn), mc, None))
    back = fx.get("back")
    if al_num_eq(nb, 1):
        r = xa_be_wasm_emit_blk(xa_air_v_blk_at(blks, 0), 0, fx, mc, a0)
        return cons(xa_obj_wasm_unreachable(head(r)), tail(r))
    elif al_truthy(back):
        a1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                xa_obj_wasm_end(__th_5)
                                        )(xa_obj_wasm_br_table(xa_be_wasm_iota(nb, None), 0, __th_4))
                                )(xa_obj_wasm_local_get(fx.get("tpc"), __th_3))
                        )(xa_be_wasm_open_blocks(nb, __th_2))
                )(xa_obj_wasm_loop(64, __th_1))
        )(a0)
        r = xa_be_wasm_emit_blks(blks, 0, nb, fx, mc, a1)
        return cons(xa_obj_wasm_unreachable(xa_obj_wasm_end(head(r))), tail(r))
    else:
        a1 = xa_be_wasm_open_blocks(al_wrap((nb - 1)), a0)
        r = xa_be_wasm_emit_blks(blks, 0, nb, fx, mc, a1)
        return cons(xa_obj_wasm_unreachable(head(r)), tail(r))

# Compile one AIR function to (list name type-params type-results locals body-rev), threading mc.
def xa_be_wasm_compile_fn(fn, dm, flm, rt_p, mc):
    nm = xa_air_fn_name(fn)
    pv = xa_be_wasm_param_vts(xa_air_fn_params(fn), None)
    rv = xa_be_wasm_res_vts(xa_air_fn_rets(fn))
    msg = xa_be_wasm_fn_unsup(fn, mc)
    if (not (msg is None)):
        raise RuntimeError(("unsupported on wasm32: " + msg + " in " + str(nm)))
    else:
        fx = xa_be_wasm_mk_fx(fn, dm, flm, rt_p, mc)
        r = xa_be_wasm_emit_body(fn, fx, mc)
        return cons([nm, pv, rv, reverse(fx.get("ltypes")), head(r)], tail(r))

# Compile a list of AIR functions, accumulating compiled records (reversed).
def xa_be_wasm_compile_fns(fns, dm, flm, rt_p, mc, acc):
    if (fns is None):
        return cons(acc, mc)
    else:
        r = xa_be_wasm_compile_fn(head(fns), dm, flm, rt_p, mc)
        return xa_be_wasm_compile_fns(tail(fns), dm, flm, rt_p, tail(r), cons(head(r), acc))

# Arithmetic/memory helpers the lowering calls (byte swap, high multiply, software FMA, alloc fill + barrier).
def xa_be_wasm_rt_helper_routines():
    return [
        [
            sym("routine"),
            "rt_wasm_bswap64",
            [[sym("x"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [
                        sym("a"),
                        sym("i64"),
                        [
                            sym("or"),
                            [sym("and"), [sym("shr"), sym("x"), 8], 71777214294589695],
                            [sym("shl"), [sym("and"), sym("x"), 71777214294589695], 8]
                        ]
                    ],
                    [
                        sym("b"),
                        sym("i64"),
                        [
                            sym("or"),
                            [sym("and"), [sym("shr"), sym("a"), 16], 281470681808895],
                            [sym("shl"), [sym("and"), sym("a"), 281470681808895], 16]
                        ]
                    ]
                ],
                [sym("ret"), [sym("or"), [sym("shr"), sym("b"), 32], [sym("shl"), sym("b"), 32]]]
            ]
        ],
        [
            sym("routine"),
            "rt_wasm_umulh",
            [[sym("a"), sym("i64")], [sym("b"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("alo"), sym("i64"), [sym("and"), sym("a"), 4294967295]],
                    [sym("ahi"), sym("i64"), [sym("shr"), sym("a"), 32]],
                    [sym("blo"), sym("i64"), [sym("and"), sym("b"), 4294967295]],
                    [sym("bhi"), sym("i64"), [sym("shr"), sym("b"), 32]],
                    [sym("p0"), sym("i64"), [sym("*"), sym("alo"), sym("blo")]],
                    [sym("p1"), sym("i64"), [sym("*"), sym("alo"), sym("bhi")]],
                    [sym("p2"), sym("i64"), [sym("*"), sym("ahi"), sym("blo")]],
                    [sym("p3"), sym("i64"), [sym("*"), sym("ahi"), sym("bhi")]],
                    [
                        sym("mid"),
                        sym("i64"),
                        [
                            sym("+"),
                            [sym("+"), [sym("shr"), sym("p0"), 32], [sym("and"), sym("p1"), 4294967295]],
                            [sym("and"), sym("p2"), 4294967295]
                        ]
                    ]
                ],
                [
                    sym("ret"),
                    [
                        sym("+"),
                        [sym("+"), [sym("+"), sym("p3"), [sym("shr"), sym("p1"), 32]], [sym("shr"), sym("p2"), 32]],
                        [sym("shr"), sym("mid"), 32]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_wasm_mulh",
            [[sym("a"), sym("i64")], [sym("b"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("h"), sym("i64"), [sym("call"), "rt_wasm_umulh", sym("a"), sym("b")]]],
                [sym("if"), [sym("<"), sym("a"), 0], [sym("set!"), sym("h"), [sym("-"), sym("h"), sym("b")]]],
                [sym("if"), [sym("<"), sym("b"), 0], [sym("set!"), sym("h"), [sym("-"), sym("h"), sym("a")]]],
                [sym("ret"), sym("h")]
            ]
        ],
        [
            sym("routine"),
            "rt_wasm_fma",
            [[sym("a"), sym("f64")], [sym("b"), sym("f64")], [sym("c"), sym("f64")]],
            sym("->"),
            [sym("f64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("f64"), [sym("fmul"), sym("a"), sym("b")]],
                    [sym("sa"), sym("f64"), [sym("fmul"), sym("a"), [sym("f"), 134217729.0]]],
                    [sym("ah"), sym("f64"), [sym("fsub"), sym("sa"), [sym("fsub"), sym("sa"), sym("a")]]],
                    [sym("al"), sym("f64"), [sym("fsub"), sym("a"), sym("ah")]],
                    [sym("sb"), sym("f64"), [sym("fmul"), sym("b"), [sym("f"), 134217729.0]]],
                    [sym("bh"), sym("f64"), [sym("fsub"), sym("sb"), [sym("fsub"), sym("sb"), sym("b")]]],
                    [sym("bl"), sym("f64"), [sym("fsub"), sym("b"), sym("bh")]],
                    [
                        sym("e"),
                        sym("f64"),
                        [
                            sym("fadd"),
                            [
                                sym("fadd"),
                                [
                                    sym("fadd"),
                                    [sym("fsub"), [sym("fmul"), sym("ah"), sym("bh")], sym("p")],
                                    [sym("fmul"), sym("ah"), sym("bl")]
                                ],
                                [sym("fmul"), sym("al"), sym("bh")]
                            ],
                            [sym("fmul"), sym("al"), sym("bl")]
                        ]
                    ],
                    [sym("s"), sym("f64"), [sym("fadd"), sym("p"), sym("c")]],
                    [sym("bb"), sym("f64"), [sym("fsub"), sym("s"), sym("p")]],
                    [
                        sym("err"),
                        sym("f64"),
                        [
                            sym("fadd"),
                            [sym("fsub"), sym("p"), [sym("fsub"), sym("s"), sym("bb")]],
                            [sym("fsub"), sym("c"), sym("bb")]
                        ]
                    ],
                    [sym("r"), sym("f64"), [sym("fadd"), sym("s"), [sym("fadd"), sym("e"), sym("err")]]]
                ],
                [
                    sym("if"),
                    [sym("f=="), [sym("fsub"), sym("r"), sym("r")], [sym("f"), 0.0]],
                    [
                        sym("if"),
                        [sym("f=="), [sym("fsub"), sym("e"), sym("e")], [sym("f"), 0.0]],
                        [sym("ret"), sym("r")]
                    ]
                ],
                [sym("ret"), [sym("fadd"), [sym("fmul"), sym("a"), sym("b")], sym("c")]]
            ]
        ],
        [
            sym("routine"),
            "rt_wasm_alloc_fill",
            [
                [sym("p"), sym("i64")],
                [sym("n"), sym("i64")],
                [sym("v"), sym("i64")],
                [sym("wbs"), sym("i64")],
                [sym("valp"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [
                        sym("sz"),
                        sym("i64"),
                        [sym("if"), [sym("<="), sym("n"), 0], 8, [sym("and"), [sym("+"), sym("n"), 7], -8]]
                    ],
                    [sym("i"), sym("i64"), 8],
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]
                ],
                [
                    sym("while"),
                    [sym("u<"), sym("i"), sym("sz")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("i")]], 0, sym("v")],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("valp"), 0],
                        [sym("!="), [sym("and"), sym("v"), 7], 0],
                        [sym("!="), sym("v"), 7]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [
                                sym("u>="),
                                [sym("-"), sym("p"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 16]], 0]],
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 32]], 0]
                            ],
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65496]], 0], 0]
                        ],
                        [
                            sym("progn"),
                            [sym("set!"), sym("i"), sym("wbs")],
                            [
                                sym("while"),
                                [sym("u<"), sym("i"), sym("sz")],
                                [sym("call-void"), "rt_rem_slot", [sym("+"), sym("p"), sym("i")], sym("v")],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]]
                            ]
                        ]
                    ]
                ],
                [sym("ret")]
            ]
        ]
    ]

# Names of every Alien-S override routine (they replace same-named portable runtime routines).
def xa_be_wasm_override_names():
    return xa_be_wasm_routine_names(xa_be_wasm_rt_override_routines(), {})

# Collect routine names of a form list into a set.
def xa_be_wasm_routine_names(forms, m):
    if (forms is None):
        return m
    else:
        return xa_be_wasm_routine_names(tail(forms), map_put(m, xa_air_rt_routine_name(head(forms)), True))

# Lower all wasm-specific Alien-S routines with runtime-wide signatures.
def xa_be_wasm_lower_own(td):
    own = xa_append_fast(
        xa_be_wasm_rt_sys_routines(),
        xa_append_fast(
            xa_be_wasm_rt_override_routines(),
            xa_append_fast(xa_be_wasm_rt_helper_routines(), xa_be_wasm_rt_ffi_routines())
        )
    )
    all = xa_append_fast(xa_air_rt_full_merged_forms_for(td), own)
    sigs = xa_be_wasm_intrinsic_sigs(xa_air_rt_scan_mod_sigs(all, xa_air_rt_default_sigs()))
    return xa_air_rt_lower_routines(own, td, sigs)

# Index of a callable by name (error when missing).
def xa_be_wasm_fidx(nm, mc):
    info = xa_be_wasm_fn_info(nm, mc)
    if (info is None):
        raise RuntimeError(("xa-be-wasm: missing function " + nm))
    else:
        return nth(0, info)

# Hand-written wasm stub specs: (name air-param-types air-rets wasm-params wasm-results).
def xa_be_wasm_stub_specs():
    return [
        ["rt_gc_entry", None, None, None, None],
        ["rt_call_clo", ["val", "i64", "ptr"], ["val"], [126, 126, 126], [126]],
        ["rt_call_clo_vec", ["val", "val"], ["val"], [126, 126], [126]],
        ["rt_sha256_blocks_shani", ["i64", "i64", "i64"], None, [126, 126, 126], None],
        ["rt_wasm_memory_size", None, ["i64"], None, [126]],
        ["rt_wasm_memory_grow", ["i64"], ["i64"], [126], [126]],
        ["rt_wasm_host_write", ["i64", "i64", "i64"], ["i64"], [126, 126, 126], [126]],
        ["rt_wasm_host_read", ["i64", "i64", "i64"], ["i64"], [126, 126, 126], [126]],
        ["rt_wasm_host_exit", ["i64"], None, [126], None],
        ["rt_wasm_clock_ns", ["i64"], ["i64"], [126], [126]],
        ["rt_sb_longjmp", ["i64"], None, [126], None],
        [
            "rt_jit_invoke_tramp",
            ["i64", "i64", "i64", "i64", "i64", "i64", "i64"],
            ["val"],
            [126, 126, 126, 126, 126, 126, 126],
            [126]
        ],
        ["rt_clone_thread", ["i64", "i64", "i64", "i64"], ["i64"], [126, 126, 126, 126], [126]],
        ["rt_lib_run_init_on_tc", ["i64"], ["i64"], [126], [126]],
        ["rt_wasm_oob_trap", None, None, None, None],
        ["rt_wasm_stack_trap", None, None, None, None],
        ["rt_wasm_reset_state", None, None, None, None],
        [
            "rt_wasm_restore_state",
            ["i64", "i64", "i64", "i64", "i64", "i64"],
            None,
            [126, 126, 126, 126, 126, 126],
            None
        ],
        ["rt_wasm_host_return", None, None, None, None]
    ]

# Append bytes copying [src, src+n) (i64 locals) to the last-error buffer (capped at 4095, NUL-terminated).
def xa_be_wasm_lasterr_append(lsrc, ln, lt, acc):
    scr = xa_be_wasm_scratch()
    __th_1 = acc
    __th_2 = xa_obj_wasm_i32_const(4095, __th_1)
    __th_3 = xa_obj_wasm_i32_const((scr + 24), __th_2)
    __th_4 = xa_obj_wasm_mem(40, 2, 0, __th_3)
    __th_5 = xa_obj_wasm_op(107, __th_4)
    __th_6 = xa_obj_wasm_local_get(ln, __th_5)
    __th_7 = xa_obj_wasm_op(167, __th_6)
    __th_8 = xa_obj_wasm_local_tee(lt, __th_7)
    __th_9 = xa_obj_wasm_i32_const(4095, __th_8)
    __th_10 = xa_obj_wasm_i32_const((scr + 24), __th_9)
    __th_11 = xa_obj_wasm_mem(40, 2, 0, __th_10)
    __th_12 = xa_obj_wasm_op(107, __th_11)
    __th_13 = xa_obj_wasm_local_get(lt, __th_12)
    __th_14 = xa_obj_wasm_op(73, __th_13)
    __th_15 = xa_obj_wasm_select(__th_14)
    __th_16 = xa_obj_wasm_local_set(lt, __th_15)
    __th_17 = xa_obj_wasm_i32_const(xa_be_wasm_lasterr(), __th_16)
    __th_18 = xa_obj_wasm_i32_const((scr + 24), __th_17)
    __th_19 = xa_obj_wasm_mem(40, 2, 0, __th_18)
    __th_20 = xa_obj_wasm_op(106, __th_19)
    __th_21 = xa_obj_wasm_local_get(lsrc, __th_20)
    __th_22 = xa_obj_wasm_op(167, __th_21)
    __th_23 = xa_obj_wasm_local_get(lt, __th_22)
    __th_24 = xa_obj_wasm_memory_copy(__th_23)
    __th_25 = xa_obj_wasm_i32_const((scr + 24), __th_24)
    __th_26 = xa_obj_wasm_i32_const((scr + 24), __th_25)
    __th_27 = xa_obj_wasm_mem(40, 2, 0, __th_26)
    __th_28 = xa_obj_wasm_local_get(lt, __th_27)
    __th_29 = xa_obj_wasm_op(106, __th_28)
    __th_30 = xa_obj_wasm_local_tee(lt, __th_29)
    __th_31 = xa_obj_wasm_mem(54, 2, 0, __th_30)
    __th_32 = xa_obj_wasm_i32_const(xa_be_wasm_lasterr(), __th_31)
    __th_33 = xa_obj_wasm_local_get(lt, __th_32)
    __th_34 = xa_obj_wasm_op(106, __th_33)
    __th_35 = xa_obj_wasm_i32_const(0, __th_34)
    return xa_obj_wasm_mem(58, 0, 0, __th_35)

# Load the table index only after checking the untagged closure address.
def xa_be_wasm_load_clo_index(clo, fx, mc, acc):
    __th_1 = acc
    __th_2 = xa_obj_wasm_local_get(clo, __th_1)
    __th_3 = xa_obj_wasm_i64_const(-8, __th_2)
    __th_4 = xa_obj_wasm_op(131, __th_3)
    __th_5 = xa_be_wasm_chk_addr(16, fx, mc, __th_4)
    __th_6 = xa_obj_wasm_mem(41, 3, 8, __th_5)
    return xa_obj_wasm_op(167, __th_6)

# Dispatch apply's vector through a counted, non-moving copy of its argument values.
def xa_be_wasm_call_vector_body(mc):
    fx = xa_be_wasm_gen_fx(2, 1030)
    vec_2 = fx.get("ti")
    argc = fx.get("ti2")
    return [
        xa_be_wasm_gen_locals(),
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        (
                                                            lambda __th_7:
                                                                (
                                                                    lambda __th_8:
                                                                        (
                                                                            lambda __th_9:
                                                                                (
                                                                                    lambda __th_10:
                                                                                        (
                                                                                            lambda __th_11:
                                                                                                (
                                                                                                    lambda __th_12:
                                                                                                        (
                                                                                                            lambda __th_13:
                                                                                                                (
                                                                                                                    lambda __th_14:
                                                                                                                        (
                                                                                                                            lambda __th_15:
                                                                                                                                (
                                                                                                                                    lambda __th_16:
                                                                                                                                        (
                                                                                                                                            lambda __th_17:
                                                                                                                                                (
                                                                                                                                                    lambda __th_18:
                                                                                                                                                        (
                                                                                                                                                            lambda __th_19:
                                                                                                                                                                (
                                                                                                                                                                    lambda __th_20:
                                                                                                                                                                        (
                                                                                                                                                                            lambda __th_21:
                                                                                                                                                                                (
                                                                                                                                                                                    lambda __th_22:
                                                                                                                                                                                        (
                                                                                                                                                                                            lambda __th_23:
                                                                                                                                                                                                (
                                                                                                                                                                                                    lambda __th_24:
                                                                                                                                                                                                        (
                                                                                                                                                                                                            lambda __th_25:
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    lambda __th_26:
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            lambda __th_27:
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    lambda __th_28:
                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                            lambda __th_29:
                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                    lambda __th_30:
                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                            lambda __th_31:
                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                    lambda __th_32:
                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                            lambda __th_33:
                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                    lambda __th_34:
                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                            lambda __th_35:
                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                    lambda __th_36:
                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                            lambda __th_37:
                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                    lambda __th_38:
                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                            lambda __th_39:
                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                    lambda __th_40:
                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                            lambda __th_41:
                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                    lambda __th_42:
                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                            lambda __th_43:
                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                    lambda __th_44:
                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                            lambda __th_45:
                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                    lambda __th_46:
                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                            lambda __th_47:
                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                    lambda __th_48:
                                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                                            lambda __th_49:
                                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                                    lambda __th_50:
                                                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                                                            lambda __th_51:
                                                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                                                    lambda __th_52:
                                                                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                                                                            lambda __th_53:
                                                                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                                                                    lambda __th_54:
                                                                                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                                                                                            lambda __th_55:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                    lambda __th_56:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                            lambda __th_57:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    lambda __th_58:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            lambda __th_59:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    lambda __th_60:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            lambda __th_61:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    lambda __th_62:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            lambda __th_63:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    lambda __th_64:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            lambda __th_65:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    lambda __th_66:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            lambda __th_67:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    lambda __th_68:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            lambda __th_69:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    lambda __th_70:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            lambda __th_71:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    lambda __th_72:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            lambda __th_73:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                xa_be_wasm_epi(fx, __th_73)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_call_indirect(xa_be_wasm_clo_type(), __th_72))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )(xa_be_wasm_load_clo_index(0, fx, mc, __th_71))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_local_get(argc, __th_70))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_local_get(fx.get("tsb"), __th_69))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_local_get(0, __th_68))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_memory_copy(__th_67))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_op(116, __th_66))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_i32_const(3, __th_65))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_local_get(argc, __th_64))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_op(106, __th_63))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_i32_const(16, __th_62))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_local_get(vec_2, __th_61))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_local_get(fx.get("tsb"), __th_60))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )(xa_be_wasm_pro(fx, mc, __th_59))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_end(__th_58))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_unreachable(__th_57))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_oob_trap", mc), __th_56))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_if(64, __th_55))
                                                                                                                                                                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_op(86, __th_54))
                                                                                                                                                                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), __th_53))
                                                                                                                                                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_op(124, __th_52))
                                                                                                                                                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_op(134, __th_51))
                                                                                                                                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_i64_const(3, __th_50))
                                                                                                                                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_local_get(fx.get("tb"), __th_49))
                                                                                                                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_op(125, __th_48))
                                                                                                                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_i64_const(4080, __th_47))
                                                                                                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_op(173, __th_46))
                                                                                                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_local_get(vec_2, __th_45))
                                                                                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_local_set(argc, __th_44))
                                                                                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_op(167, __th_43))
                                                                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_local_get(fx.get("tb"), __th_42))
                                                                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_end(__th_41))
                                                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_unreachable(__th_40))
                                                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_call(xa_be_wasm_fidx("rt_prim_oob", mc), __th_39))
                                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_if(64, __th_38))
                                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_op(86, __th_37))
                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_i64_const(1030, __th_36))
                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_local_tee(fx.get("tb"), __th_35))
                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_mem(41, 3, 8, __th_34))
                                                                                                                                                                                                                                                                                )(xa_obj_wasm_local_get(vec_2, __th_33))
                                                                                                                                                                                                                                                                        )(xa_obj_wasm_end(__th_32))
                                                                                                                                                                                                                                                                )(xa_obj_wasm_unreachable(__th_31))
                                                                                                                                                                                                                                                        )(xa_obj_wasm_call(xa_be_wasm_fidx("rt_err_not_vec", mc), __th_30))
                                                                                                                                                                                                                                                )(xa_obj_wasm_if(64, __th_29))
                                                                                                                                                                                                                                        )(xa_obj_wasm_op(82, __th_28))
                                                                                                                                                                                                                                )(xa_obj_wasm_i64_const(104, __th_27))
                                                                                                                                                                                                                        )(xa_obj_wasm_op(131, __th_26))
                                                                                                                                                                                                                )(xa_obj_wasm_i64_const(248, __th_25))
                                                                                                                                                                                                        )(xa_obj_wasm_mem(41, 3, 0, __th_24))
                                                                                                                                                                                                )(xa_obj_wasm_local_tee(vec_2, __th_23))
                                                                                                                                                                                        )(xa_be_wasm_chk_addr(16, fx, mc, __th_22))
                                                                                                                                                                                )(xa_obj_wasm_op(125, __th_21))
                                                                                                                                                                        )(xa_obj_wasm_i64_const(5, __th_20))
                                                                                                                                                                )(xa_obj_wasm_local_get(1, __th_19))
                                                                                                                                                        )(xa_obj_wasm_end(__th_18))
                                                                                                                                                )(xa_obj_wasm_unreachable(__th_17))
                                                                                                                                        )(xa_obj_wasm_call(xa_be_wasm_fidx("rt_err_not_vec", mc), __th_16))
                                                                                                                                )(xa_obj_wasm_if(64, __th_15))
                                                                                                                        )(xa_obj_wasm_op(82, __th_14))
                                                                                                                )(xa_obj_wasm_i64_const(5, __th_13))
                                                                                                        )(xa_obj_wasm_op(131, __th_12))
                                                                                                )(xa_obj_wasm_i64_const(7, __th_11))
                                                                                        )(xa_obj_wasm_local_get(1, __th_10))
                                                                                )(xa_obj_wasm_end(__th_9))
                                                                        )(xa_obj_wasm_unreachable(__th_8))
                                                                )(xa_obj_wasm_call(xa_be_wasm_fidx("rt_err_notfn", mc), __th_7))
                                                        )(xa_obj_wasm_if(64, __th_6))
                                                )(xa_obj_wasm_op(82, __th_5))
                                        )(xa_obj_wasm_i64_const(4, __th_4))
                                )(xa_obj_wasm_op(131, __th_3))
                        )(xa_obj_wasm_i64_const(7, __th_2))
                )(xa_obj_wasm_local_get(0, __th_1))
        )(None)
    ]

# Build the wasm body (reversed) of a handwritten runtime intrinsic; returns (locals body-rev).
def xa_be_wasm_stub_body(nm, mc):
    wasi = mc.get("wasi")
    scr = xa_be_wasm_scratch()
    if al_equal(nm, "rt_gc_entry"):
        return [None, xa_obj_wasm_call(xa_be_wasm_fidx("rt_gc_run", mc), None)]
    elif al_equal(nm, "rt_call_clo"):
        return [
            [126],
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (
                                                        lambda __th_6:
                                                            (
                                                                lambda __th_7:
                                                                    (
                                                                        lambda __th_8:
                                                                            (
                                                                                lambda __th_9:
                                                                                    (
                                                                                        lambda __th_10:
                                                                                            (
                                                                                                lambda __th_11:
                                                                                                    (
                                                                                                        lambda __th_12:
                                                                                                            (
                                                                                                                lambda __th_13:
                                                                                                                    (
                                                                                                                        lambda __th_14:
                                                                                                                            (
                                                                                                                                lambda __th_15:
                                                                                                                                    (
                                                                                                                                        lambda __th_16:
                                                                                                                                            xa_obj_wasm_return_call_indirect(xa_be_wasm_clo_type(), __th_16)
                                                                                                                                    )(xa_be_wasm_load_clo_index(0, map_put({}, "ta", 3), mc, __th_15))
                                                                                                                            )(xa_obj_wasm_op(167, __th_14))
                                                                                                                    )(xa_obj_wasm_local_get(1, __th_13))
                                                                                                            )(xa_obj_wasm_op(167, __th_12))
                                                                                                    )(xa_obj_wasm_local_get(2, __th_11))
                                                                                            )(xa_obj_wasm_local_get(0, __th_10))
                                                                                    )(xa_obj_wasm_end(__th_9))
                                                                            )(xa_obj_wasm_unreachable(__th_8))
                                                                    )(xa_obj_wasm_call(xa_be_wasm_fidx("rt_err_notfn", mc), __th_7))
                                                            )(xa_obj_wasm_if(64, __th_6))
                                                    )(xa_obj_wasm_op(82, __th_5))
                                            )(xa_obj_wasm_i64_const(4, __th_4))
                                    )(xa_obj_wasm_op(131, __th_3))
                            )(xa_obj_wasm_i64_const(7, __th_2))
                    )(xa_obj_wasm_local_get(0, __th_1))
            )(None)
        ]
    elif al_equal(nm, "rt_call_clo_vec"):
        return xa_be_wasm_call_vector_body(mc)
    elif (al_equal(nm, "rt_sha256_blocks_shani") or
        al_equal(nm, "rt_sb_longjmp") or
        al_equal(nm, "rt_jit_invoke_tramp") or
        al_equal(nm, "rt_lib_run_init_on_tc")):
        return [None, xa_obj_wasm_unreachable(None)]
    elif al_equal(nm, "rt_clone_thread"):
        return [None, xa_obj_wasm_i64_const(-38, None)]
    elif al_equal(nm, "rt_wasm_memory_size"):
        return [
            [126],
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (
                                                        lambda __th_6:
                                                            (
                                                                lambda __th_7:
                                                                    (
                                                                        lambda __th_8:
                                                                            (
                                                                                lambda __th_9:
                                                                                    xa_obj_wasm_local_get(0, __th_9)
                                                                            )(xa_obj_wasm_global_set(xa_be_wasm_g_memlim(), __th_8))
                                                                    )(xa_obj_wasm_op(125, __th_7))
                                                            )(xa_obj_wasm_i64_const(4096, __th_6))
                                                    )(xa_obj_wasm_op(134, __th_5))
                                            )(xa_obj_wasm_i64_const(16, __th_4))
                                    )(xa_obj_wasm_local_tee(0, __th_3))
                            )(xa_obj_wasm_op(173, __th_2))
                    )(xa_obj_wasm_memory_size(__th_1))
            )(None)
        ]
    elif al_equal(nm, "rt_wasm_memory_grow"):
        return [
            [127],
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (
                                                        lambda __th_6:
                                                            (
                                                                lambda __th_7:
                                                                    (
                                                                        lambda __th_8:
                                                                            (
                                                                                lambda __th_9:
                                                                                    (
                                                                                        lambda __th_10:
                                                                                            (
                                                                                                lambda __th_11:
                                                                                                    (
                                                                                                        lambda __th_12:
                                                                                                            (
                                                                                                                lambda __th_13:
                                                                                                                    (
                                                                                                                        lambda __th_14:
                                                                                                                            (
                                                                                                                                lambda __th_15:
                                                                                                                                    (
                                                                                                                                        lambda __th_16:
                                                                                                                                            (lambda __th_17: xa_obj_wasm_op(172, __th_17))(xa_obj_wasm_local_get(1, __th_16))
                                                                                                                                    )(xa_obj_wasm_end(__th_15))
                                                                                                                            )(xa_obj_wasm_global_set(xa_be_wasm_g_memlim(), __th_14))
                                                                                                                    )(xa_obj_wasm_op(125, __th_13))
                                                                                                            )(xa_obj_wasm_i64_const(4096, __th_12))
                                                                                                    )(xa_obj_wasm_op(134, __th_11))
                                                                                            )(xa_obj_wasm_i64_const(16, __th_10))
                                                                                    )(xa_obj_wasm_op(173, __th_9))
                                                                            )(xa_obj_wasm_memory_size(__th_8))
                                                                    )(xa_obj_wasm_if(64, __th_7))
                                                            )(xa_obj_wasm_op(71, __th_6))
                                                    )(xa_obj_wasm_i32_const(-1, __th_5))
                                            )(xa_obj_wasm_local_tee(1, __th_4))
                                    )(xa_obj_wasm_memory_grow(__th_3))
                            )(xa_obj_wasm_op(167, __th_2))
                    )(xa_obj_wasm_local_get(0, __th_1))
            )(None)
        ]
    elif al_equal(nm, "rt_wasm_host_write"):
        pre = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (lambda __th_6: xa_obj_wasm_end(__th_6))(xa_be_wasm_lasterr_append(1, 2, 3, __th_5))
                                        )(xa_obj_wasm_if(64, __th_4))
                                )(xa_obj_wasm_op(81, __th_3))
                        )(xa_obj_wasm_i64_const(2, __th_2))
                )(xa_obj_wasm_local_get(0, __th_1))
        )(None)
        if al_truthy(wasi):
            return [
                [127],
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                (
                                                    lambda __th_5:
                                                        (
                                                            lambda __th_6:
                                                                (
                                                                    lambda __th_7:
                                                                        (
                                                                            lambda __th_8:
                                                                                (
                                                                                    lambda __th_9:
                                                                                        (
                                                                                            lambda __th_10:
                                                                                                (
                                                                                                    lambda __th_11:
                                                                                                        (
                                                                                                            lambda __th_12:
                                                                                                                (
                                                                                                                    lambda __th_13:
                                                                                                                        (
                                                                                                                            lambda __th_14:
                                                                                                                                (
                                                                                                                                    lambda __th_15:
                                                                                                                                        (
                                                                                                                                            lambda __th_16:
                                                                                                                                                (
                                                                                                                                                    lambda __th_17:
                                                                                                                                                        (
                                                                                                                                                            lambda __th_18:
                                                                                                                                                                (
                                                                                                                                                                    lambda __th_19:
                                                                                                                                                                        (
                                                                                                                                                                            lambda __th_20:
                                                                                                                                                                                (
                                                                                                                                                                                    lambda __th_21:
                                                                                                                                                                                        (
                                                                                                                                                                                            lambda __th_22:
                                                                                                                                                                                                (
                                                                                                                                                                                                    lambda __th_23:
                                                                                                                                                                                                        (lambda __th_24: xa_obj_wasm_end(__th_24))(xa_obj_wasm_mem(53, 2, 0, __th_23))
                                                                                                                                                                                                )(xa_obj_wasm_i32_const((scr + 32), __th_22))
                                                                                                                                                                                        )(xa_obj_wasm_else(__th_21))
                                                                                                                                                                                )(xa_obj_wasm_op(125, __th_20))
                                                                                                                                                                        )(xa_obj_wasm_op(173, __th_19))
                                                                                                                                                                )(xa_obj_wasm_local_get(3, __th_18))
                                                                                                                                                        )(xa_obj_wasm_i64_const(0, __th_17))
                                                                                                                                                )(xa_obj_wasm_if(126, __th_16))
                                                                                                                                        )(xa_obj_wasm_local_tee(3, __th_15))
                                                                                                                                )(xa_obj_wasm_call(xa_be_wasm_fidx("wasi_fd_write", mc), __th_14))
                                                                                                                        )(xa_obj_wasm_i32_const((scr + 32), __th_13))
                                                                                                                )(xa_obj_wasm_i32_const(1, __th_12))
                                                                                                        )(xa_obj_wasm_i32_const((scr + 16), __th_11))
                                                                                                )(xa_obj_wasm_op(167, __th_10))
                                                                                        )(xa_obj_wasm_local_get(0, __th_9))
                                                                                )(xa_obj_wasm_mem(54, 2, 0, __th_8))
                                                                        )(xa_obj_wasm_op(167, __th_7))
                                                                )(xa_obj_wasm_local_get(2, __th_6))
                                                        )(xa_obj_wasm_i32_const((scr + 20), __th_5))
                                                )(xa_obj_wasm_mem(54, 2, 0, __th_4))
                                        )(xa_obj_wasm_op(167, __th_3))
                                )(xa_obj_wasm_local_get(1, __th_2))
                        )(xa_obj_wasm_i32_const((scr + 16), __th_1))
                )(pre)
            ]
        else:
            return [
                [127],
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                (
                                                    lambda __th_5:
                                                        (
                                                            lambda __th_6:
                                                                (
                                                                    lambda __th_7:
                                                                        (
                                                                            lambda __th_8:
                                                                                (
                                                                                    lambda __th_9:
                                                                                        (
                                                                                            lambda __th_10:
                                                                                                (
                                                                                                    lambda __th_11:
                                                                                                        (
                                                                                                            lambda __th_12:
                                                                                                                (
                                                                                                                    lambda __th_13:
                                                                                                                        (
                                                                                                                            lambda __th_14:
                                                                                                                                (
                                                                                                                                    lambda __th_15:
                                                                                                                                        (
                                                                                                                                            lambda __th_16:
                                                                                                                                                (
                                                                                                                                                    lambda __th_17:
                                                                                                                                                        (
                                                                                                                                                            lambda __th_18:
                                                                                                                                                                (
                                                                                                                                                                    lambda __th_19:
                                                                                                                                                                        (
                                                                                                                                                                            lambda __th_20:
                                                                                                                                                                                (
                                                                                                                                                                                    lambda __th_21:
                                                                                                                                                                                        (
                                                                                                                                                                                            lambda __th_22:
                                                                                                                                                                                                (
                                                                                                                                                                                                    lambda __th_23:
                                                                                                                                                                                                        (
                                                                                                                                                                                                            lambda __th_24:
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    lambda __th_25:
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            lambda __th_26:
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    lambda __th_27:
                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                            lambda __th_28:
                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                    lambda __th_29:
                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                            lambda __th_30:
                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                    lambda __th_31:
                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                            lambda __th_32:
                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                    lambda __th_33:
                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                            lambda __th_34:
                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                    lambda __th_35:
                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                            lambda __th_36:
                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                    lambda __th_37:
                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                            lambda __th_38:
                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                    lambda __th_39:
                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                            lambda __th_40:
                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                    lambda __th_41:
                                                                                                                                                                                                                                                                                                                                                        (lambda __th_42: xa_obj_wasm_local_get(2, __th_42))(xa_obj_wasm_mem(54, 2, 0, __th_41))
                                                                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_op(106, __th_40))
                                                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_local_get(3, __th_39))
                                                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_mem(40, 2, 0, __th_38))
                                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_i32_const(scr, __th_37))
                                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_i32_const(scr, __th_36))
                                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_memory_copy(__th_35))
                                                                                                                                                                                                                                                                                                )(xa_obj_wasm_local_get(3, __th_34))
                                                                                                                                                                                                                                                                                        )(xa_obj_wasm_op(167, __th_33))
                                                                                                                                                                                                                                                                                )(xa_obj_wasm_local_get(1, __th_32))
                                                                                                                                                                                                                                                                        )(xa_obj_wasm_op(106, __th_31))
                                                                                                                                                                                                                                                                )(xa_obj_wasm_mem(40, 2, 0, __th_30))
                                                                                                                                                                                                                                                        )(xa_obj_wasm_i32_const(scr, __th_29))
                                                                                                                                                                                                                                                )(xa_obj_wasm_i32_const(xa_be_wasm_outbuf(), __th_28))
                                                                                                                                                                                                                                        )(xa_obj_wasm_local_set(3, __th_27))
                                                                                                                                                                                                                                )(xa_obj_wasm_select(__th_26))
                                                                                                                                                                                                                        )(xa_obj_wasm_op(73, __th_25))
                                                                                                                                                                                                                )(xa_obj_wasm_local_get(3, __th_24))
                                                                                                                                                                                                        )(xa_obj_wasm_op(107, __th_23))
                                                                                                                                                                                                )(xa_obj_wasm_mem(40, 2, 0, __th_22))
                                                                                                                                                                                        )(xa_obj_wasm_i32_const(scr, __th_21))
                                                                                                                                                                                )(xa_obj_wasm_i32_const(xa_be_wasm_outbuf_cap(), __th_20))
                                                                                                                                                                        )(xa_obj_wasm_local_tee(3, __th_19))
                                                                                                                                                                )(xa_obj_wasm_op(167, __th_18))
                                                                                                                                                        )(xa_obj_wasm_local_get(2, __th_17))
                                                                                                                                                )(xa_obj_wasm_op(107, __th_16))
                                                                                                                                        )(xa_obj_wasm_mem(40, 2, 0, __th_15))
                                                                                                                                )(xa_obj_wasm_i32_const(scr, __th_14))
                                                                                                                        )(xa_obj_wasm_i32_const(xa_be_wasm_outbuf_cap(), __th_13))
                                                                                                                )(xa_obj_wasm_end(__th_12))
                                                                                                        )(xa_obj_wasm_return(__th_11))
                                                                                                )(xa_obj_wasm_i64_const(-9, __th_10))
                                                                                        )(xa_obj_wasm_if(64, __th_9))
                                                                                )(xa_obj_wasm_op(69, __th_8))
                                                                        )(xa_obj_wasm_op(114, __th_7))
                                                                )(xa_obj_wasm_op(81, __th_6))
                                                        )(xa_obj_wasm_i64_const(2, __th_5))
                                                )(xa_obj_wasm_local_get(0, __th_4))
                                        )(xa_obj_wasm_op(81, __th_3))
                                )(xa_obj_wasm_i64_const(1, __th_2))
                        )(xa_obj_wasm_local_get(0, __th_1))
                )(pre)
            ]
    elif al_equal(nm, "rt_wasm_host_read"):
        if al_truthy(wasi):
            return [
                [127],
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                (
                                                    lambda __th_5:
                                                        (
                                                            lambda __th_6:
                                                                (
                                                                    lambda __th_7:
                                                                        (
                                                                            lambda __th_8:
                                                                                (
                                                                                    lambda __th_9:
                                                                                        (
                                                                                            lambda __th_10:
                                                                                                (
                                                                                                    lambda __th_11:
                                                                                                        (
                                                                                                            lambda __th_12:
                                                                                                                (
                                                                                                                    lambda __th_13:
                                                                                                                        (
                                                                                                                            lambda __th_14:
                                                                                                                                (
                                                                                                                                    lambda __th_15:
                                                                                                                                        (
                                                                                                                                            lambda __th_16:
                                                                                                                                                (
                                                                                                                                                    lambda __th_17:
                                                                                                                                                        (
                                                                                                                                                            lambda __th_18:
                                                                                                                                                                (
                                                                                                                                                                    lambda __th_19:
                                                                                                                                                                        (
                                                                                                                                                                            lambda __th_20:
                                                                                                                                                                                (
                                                                                                                                                                                    lambda __th_21:
                                                                                                                                                                                        (
                                                                                                                                                                                            lambda __th_22:
                                                                                                                                                                                                (
                                                                                                                                                                                                    lambda __th_23:
                                                                                                                                                                                                        (lambda __th_24: xa_obj_wasm_end(__th_24))(xa_obj_wasm_mem(53, 2, 0, __th_23))
                                                                                                                                                                                                )(xa_obj_wasm_i32_const((scr + 32), __th_22))
                                                                                                                                                                                        )(xa_obj_wasm_else(__th_21))
                                                                                                                                                                                )(xa_obj_wasm_op(125, __th_20))
                                                                                                                                                                        )(xa_obj_wasm_op(173, __th_19))
                                                                                                                                                                )(xa_obj_wasm_local_get(3, __th_18))
                                                                                                                                                        )(xa_obj_wasm_i64_const(0, __th_17))
                                                                                                                                                )(xa_obj_wasm_if(126, __th_16))
                                                                                                                                        )(xa_obj_wasm_local_tee(3, __th_15))
                                                                                                                                )(xa_obj_wasm_call(xa_be_wasm_fidx("wasi_fd_read", mc), __th_14))
                                                                                                                        )(xa_obj_wasm_i32_const((scr + 32), __th_13))
                                                                                                                )(xa_obj_wasm_i32_const(1, __th_12))
                                                                                                        )(xa_obj_wasm_i32_const((scr + 16), __th_11))
                                                                                                )(xa_obj_wasm_op(167, __th_10))
                                                                                        )(xa_obj_wasm_local_get(0, __th_9))
                                                                                )(xa_obj_wasm_mem(54, 2, 0, __th_8))
                                                                        )(xa_obj_wasm_op(167, __th_7))
                                                                )(xa_obj_wasm_local_get(2, __th_6))
                                                        )(xa_obj_wasm_i32_const((scr + 20), __th_5))
                                                )(xa_obj_wasm_mem(54, 2, 0, __th_4))
                                        )(xa_obj_wasm_op(167, __th_3))
                                )(xa_obj_wasm_local_get(1, __th_2))
                        )(xa_obj_wasm_i32_const((scr + 16), __th_1))
                )(None)
            ]
        else:
            return [None, xa_obj_wasm_i64_const(0, None)]
    elif al_equal(nm, "rt_wasm_host_exit"):
        if (al_truthy(wasi) and (not al_truthy(mc.get("lib-p")))):
            return [
                None,
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                xa_obj_wasm_unreachable(__th_4)
                                        )(xa_obj_wasm_call(xa_be_wasm_fidx("wasi_proc_exit", mc), __th_3))
                                )(xa_obj_wasm_op(167, __th_2))
                        )(xa_obj_wasm_local_get(0, __th_1))
                )(None)
            ]
        else:
            return [
                None,
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                xa_obj_wasm_throw(xa_be_wasm_exit_tag(), __th_4)
                                        )(xa_obj_wasm_mem(55, 3, 0, __th_3))
                                )(xa_obj_wasm_local_get(0, __th_2))
                        )(xa_obj_wasm_i32_const((scr + 8), __th_1))
                )(None)
            ]
    elif al_equal(nm, "rt_wasm_clock_ns"):
        if al_truthy(wasi):
            return [
                None,
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                (
                                                    lambda __th_5:
                                                        (
                                                            lambda __th_6:
                                                                (
                                                                    lambda __th_7:
                                                                        (
                                                                            lambda __th_8:
                                                                                (
                                                                                    lambda __th_9:
                                                                                        (
                                                                                            lambda __th_10:
                                                                                                (
                                                                                                    lambda __th_11:
                                                                                                        (
                                                                                                            lambda __th_12:
                                                                                                                (
                                                                                                                    lambda __th_13:
                                                                                                                        (
                                                                                                                            lambda __th_14:
                                                                                                                                (
                                                                                                                                    lambda __th_15:
                                                                                                                                        (
                                                                                                                                            lambda __th_16:
                                                                                                                                                (
                                                                                                                                                    lambda __th_17:
                                                                                                                                                        (lambda __th_18: xa_obj_wasm_end(__th_18))(xa_obj_wasm_mem(41, 3, 0, __th_17))
                                                                                                                                                )(xa_obj_wasm_i32_const((scr + 48), __th_16))
                                                                                                                                        )(xa_obj_wasm_else(__th_15))
                                                                                                                                )(xa_obj_wasm_i64_const(-5, __th_14))
                                                                                                                        )(xa_obj_wasm_if(126, __th_13))
                                                                                                                )(xa_obj_wasm_call(xa_be_wasm_fidx("wasi_clock_time_get", mc), __th_12))
                                                                                                        )(xa_obj_wasm_i32_const((scr + 48), __th_11))
                                                                                                )(xa_obj_wasm_i64_const(1, __th_10))
                                                                                        )(xa_obj_wasm_end(__th_9))
                                                                                )(xa_obj_wasm_op(167, __th_8))
                                                                        )(xa_obj_wasm_local_get(0, __th_7))
                                                                )(xa_obj_wasm_else(__th_6))
                                                        )(xa_obj_wasm_i32_const(1, __th_5))
                                                )(xa_obj_wasm_if(127, __th_4))
                                        )(xa_obj_wasm_op(86, __th_3))
                                )(xa_obj_wasm_i64_const(3, __th_2))
                        )(xa_obj_wasm_local_get(0, __th_1))
                )(None)
            ]
        else:
            return [
                None,
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                (
                                                    lambda __th_5:
                                                        (
                                                            lambda __th_6:
                                                                (
                                                                    lambda __th_7:
                                                                        (lambda __th_8: xa_obj_wasm_mem(41, 3, 0, __th_8))(xa_obj_wasm_i32_const((scr + 48), __th_7))
                                                                )(xa_obj_wasm_mem(55, 3, 0, __th_6))
                                                        )(xa_obj_wasm_op(124, __th_5))
                                                )(xa_obj_wasm_i64_const(1000, __th_4))
                                        )(xa_obj_wasm_mem(41, 3, 0, __th_3))
                                )(xa_obj_wasm_i32_const((scr + 48), __th_2))
                        )(xa_obj_wasm_i32_const((scr + 48), __th_1))
                )(None)
            ]
    elif al_equal(nm, "rt_wasm_oob_trap"):
        return [None, xa_be_wasm_fatal_stub_body("rt_wasm_msg_oob", al_len(xa_be_wasm_msg_oob()), mc)]
    elif al_equal(nm, "rt_wasm_stack_trap"):
        return [None, xa_be_wasm_fatal_stub_body("rt_wasm_msg_stk", al_len(xa_be_wasm_msg_stk()), mc)]
    elif al_equal(nm, "rt_wasm_reset_state"):
        return [[127], xa_be_wasm_reset_state_body(mc)]
    elif al_equal(nm, "rt_wasm_restore_state"):
        return [None, xa_be_wasm_restore_state_body(mc)]
    elif al_equal(nm, "rt_wasm_host_return"):
        return [[127], xa_be_wasm_host_return_body(mc)]
    else:
        raise RuntimeError(("xa-be-wasm: no stub body for " + nm))

# Report a fatal runtime error from the static message at data label lbl (n bytes) without touching the shadow stack:
# write it to stderr (also the last-error buffer of export-c callers), then leave through rt_wasm_host_exit (WASI
# proc_exit in a standalone WASI module, else the exit tag that export-c wrappers and the entry point catch).
def xa_be_wasm_fatal_stub_body(lbl, n, mc):
    __th_1 = None
    __th_2 = xa_obj_wasm_i64_const(2, __th_1)
    __th_3 = xa_be_wasm_addr64(lbl, 0, __th_2)
    __th_4 = xa_obj_wasm_i64_const(n, __th_3)
    __th_5 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_host_write", mc), __th_4)
    __th_6 = xa_obj_wasm_drop(__th_5)
    __th_7 = xa_obj_wasm_i64_const(1, __th_6)
    __th_8 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_host_exit", mc), __th_7)
    return xa_obj_wasm_unreachable(__th_8)

# Unwind the with-arena depth to the i64 pushed by the reversed fragment tgt, calling rt_arena_unwind_to_depth only
# when it differs from TC[65496].
def xa_be_wasm_unwind_arena_to(tgt, mc, acc):
    __th_1 = acc
    __th_2 = xa_obj_wasm_i32_const(xa_be_wasm_tc_arena_depth(), __th_1)
    __th_3 = xa_obj_wasm_mem(41, 3, 0, __th_2)
    __th_4 = xa_be_wasm_acc_append(tgt, __th_3)
    __th_5 = xa_obj_wasm_op(82, __th_4)
    __th_6 = xa_obj_wasm_if(64, __th_5)
    __th_7 = xa_be_wasm_acc_append(tgt, __th_6)
    __th_8 = xa_obj_wasm_i64_const(1, __th_7)
    __th_9 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_arena_unwind_to_depth", mc), __th_8)
    return xa_obj_wasm_end(__th_9)

# Release FFI cleanup buffers down to the list head pushed by the reversed fragment tgt, calling rt_ffi_cleanup_unwind
# only when it differs from TC[70064].
def xa_be_wasm_unwind_ffi_to(tgt, mc, acc):
    __th_1 = acc
    __th_2 = xa_obj_wasm_i32_const(xa_be_wasm_tc_ffi_top(), __th_1)
    __th_3 = xa_obj_wasm_mem(41, 3, 0, __th_2)
    __th_4 = xa_be_wasm_acc_append(tgt, __th_3)
    __th_5 = xa_obj_wasm_op(82, __th_4)
    __th_6 = xa_obj_wasm_if(64, __th_5)
    __th_7 = xa_be_wasm_acc_append(tgt, __th_6)
    __th_8 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_cleanup_unwind", mc), __th_7)
    return xa_obj_wasm_end(__th_8)

# Store the i64 pushed by the reversed fragment tgt as the c-str scratch arena top (TC[70080]).
def xa_be_wasm_set_cstr_top(tgt, acc):
    __th_1 = acc
    __th_2 = xa_obj_wasm_i32_const(xa_be_wasm_tc_cstr_top(), __th_1)
    __th_3 = xa_be_wasm_acc_append(tgt, __th_2)
    return xa_obj_wasm_mem(55, 3, 0, __th_3)

# Body of rt_wasm_restore_state(ssp fp ad fc cs ir): reinstate the activation state an export-c wrapper or the entry
# point saved on entry, releasing the arenas and FFI buffers the activation left behind.
def xa_be_wasm_restore_state_body(mc):
    __th_1 = None
    __th_2 = xa_obj_wasm_local_get(0, __th_1)
    __th_3 = xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), __th_2)
    __th_4 = xa_obj_wasm_local_get(1, __th_3)
    __th_5 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), __th_4)
    __th_6 = xa_be_wasm_unwind_arena_to(xa_obj_wasm_local_get(2, None), mc, __th_5)
    __th_7 = xa_be_wasm_unwind_ffi_to(xa_obj_wasm_local_get(3, None), mc, __th_6)
    __th_8 = xa_be_wasm_set_cstr_top(xa_obj_wasm_local_get(4, None), __th_7)
    __th_9 = xa_obj_wasm_local_get(5, __th_8)
    return xa_obj_wasm_global_set(xa_be_wasm_g_imp_rec(), __th_9)

# Body of rt_wasm_host_return: pop the host import record at $imp_rec once the import returned, restoring the caller's
# $ssp, $fp and in-wasm flag and unwinding arena or FFI state a nested export left behind if the host caught its trap
# (the import result stays on the caller's operand stack). $fp is back on the caller's live frame before the unwind
# routines run (a collection they trigger walks that chain), and the record stays reserved until its fields are read.
def xa_be_wasm_host_return_body(mc):
    rec = xa_obj_wasm_local_get(0, None)
    __th_1 = None
    __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_imp_rec(), __th_1)
    __th_3 = xa_obj_wasm_op(167, __th_2)
    __th_4 = xa_obj_wasm_local_set(0, __th_3)
    __th_5 = xa_obj_wasm_local_get(0, __th_4)
    __th_6 = xa_obj_wasm_op(173, __th_5)
    __th_7 = xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), __th_6)
    __th_8 = xa_obj_wasm_local_get(0, __th_7)
    __th_9 = xa_obj_wasm_mem(41, 3, 8, __th_8)
    __th_10 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), __th_9)
    __th_11 = xa_be_wasm_unwind_arena_to(xa_obj_wasm_mem(41, 3, 16, rec), mc, __th_10)
    __th_12 = xa_be_wasm_unwind_ffi_to(xa_obj_wasm_mem(41, 3, 24, rec), mc, __th_11)
    __th_13 = xa_be_wasm_set_cstr_top(xa_obj_wasm_mem(41, 3, 32, rec), __th_12)
    __th_14 = xa_obj_wasm_local_get(0, __th_13)
    __th_15 = xa_obj_wasm_mem(41, 3, 40, __th_14)
    __th_16 = xa_obj_wasm_op(167, __th_15)
    __th_17 = xa_obj_wasm_global_set(xa_be_wasm_g_act(), __th_16)
    __th_18 = xa_obj_wasm_local_get(0, __th_17)
    __th_19 = xa_obj_wasm_mem(41, 3, 0, __th_18)
    __th_20 = xa_obj_wasm_global_set(xa_be_wasm_g_imp_rec(), __th_19)
    __th_21 = xa_obj_wasm_local_get(0, __th_20)
    __th_22 = xa_obj_wasm_op(173, __th_21)
    __th_23 = xa_obj_wasm_i64_const(xa_be_wasm_host_rec_size(), __th_22)
    __th_24 = xa_obj_wasm_op(124, __th_23)
    return xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), __th_24)

# Body of rt_wasm_reset_state, run when a host entry finds the in-wasm flag still set (an uncatchable trap killed the
# previous activation): with no suspended host import return to the idle baseline, else roll back to the innermost
# import record, whose caller may still be live. Clears the flag.
def xa_be_wasm_reset_state_body(mc):
    rec = xa_obj_wasm_local_get(0, None)
    zero = xa_obj_wasm_i64_const(0, None)
    __th_1 = None
    __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_imp_rec(), __th_1)
    __th_3 = xa_obj_wasm_op(80, __th_2)
    __th_4 = xa_obj_wasm_if(64, __th_3)
    __th_5 = xa_obj_wasm_i64_const(xa_be_wasm_shadow_hi(), __th_4)
    __th_6 = xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), __th_5)
    __th_7 = xa_obj_wasm_i64_const(0, __th_6)
    __th_8 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), __th_7)
    __th_9 = xa_be_wasm_unwind_arena_to(zero, mc, __th_8)
    __th_10 = xa_be_wasm_unwind_ffi_to(zero, mc, __th_9)
    __th_11 = xa_be_wasm_set_cstr_top(zero, __th_10)
    __th_12 = xa_obj_wasm_else(__th_11)
    __th_13 = xa_obj_wasm_global_get(xa_be_wasm_g_imp_rec(), __th_12)
    __th_14 = xa_obj_wasm_op(167, __th_13)
    __th_15 = xa_obj_wasm_local_set(0, __th_14)
    __th_16 = xa_obj_wasm_local_get(0, __th_15)
    __th_17 = xa_obj_wasm_op(173, __th_16)
    __th_18 = xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), __th_17)
    __th_19 = xa_obj_wasm_local_get(0, __th_18)
    __th_20 = xa_obj_wasm_mem(41, 3, 8, __th_19)
    __th_21 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), __th_20)
    __th_22 = xa_be_wasm_unwind_arena_to(xa_obj_wasm_mem(41, 3, 16, rec), mc, __th_21)
    __th_23 = xa_be_wasm_unwind_ffi_to(xa_obj_wasm_mem(41, 3, 24, rec), mc, __th_22)
    __th_24 = xa_be_wasm_set_cstr_top(xa_obj_wasm_mem(41, 3, 32, rec), __th_23)
    __th_25 = xa_obj_wasm_end(__th_24)
    __th_26 = xa_obj_wasm_i32_const(0, __th_25)
    return xa_obj_wasm_global_set(xa_be_wasm_g_act(), __th_26)

# Root a variadic tail handoff before calling code that can allocate or enter another closure.
def xa_be_wasm_thunk_var(info, rvt, mc, acc):
    fx = xa_be_wasm_gen_fx(3, 1024)
    __th_1 = acc
    __th_2 = xa_obj_wasm_local_get(1, __th_1)
    __th_3 = xa_be_wasm_addr32("rt_wasm_tail_argv", 0, __th_2)
    __th_4 = xa_obj_wasm_op(70, __th_3)
    __th_5 = xa_obj_wasm_if((64 if (rvt is None) else rvt), __th_4)
    __th_6 = xa_be_wasm_pro(fx, mc, __th_5)
    __th_7 = xa_obj_wasm_local_get(fx.get("tsb"), __th_6)
    __th_8 = xa_obj_wasm_local_get(1, __th_7)
    __th_9 = xa_obj_wasm_local_get(2, __th_8)
    __th_10 = xa_obj_wasm_i32_const(3, __th_9)
    __th_11 = xa_obj_wasm_op(116, __th_10)
    __th_12 = xa_obj_wasm_memory_copy(__th_11)
    __th_13 = xa_obj_wasm_local_get(2, __th_12)
    __th_14 = xa_obj_wasm_op(173, __th_13)
    __th_15 = xa_obj_wasm_local_get(fx.get("tsb"), __th_14)
    __th_16 = xa_obj_wasm_op(173, __th_15)
    __th_17 = xa_obj_wasm_call(nth(0, info), __th_16)
    __th_18 = xa_be_wasm_epi(fx, __th_17)
    __th_19 = xa_obj_wasm_else(__th_18)
    __th_20 = xa_obj_wasm_local_get(2, __th_19)
    __th_21 = xa_obj_wasm_op(173, __th_20)
    __th_22 = xa_obj_wasm_local_get(1, __th_21)
    __th_23 = xa_obj_wasm_op(173, __th_22)
    __th_24 = xa_obj_wasm_call(nth(0, info), __th_23)
    return xa_obj_wasm_end(__th_24)

# Build the closure-entry thunk (env i64, argv i32, argc i32) -> i64 for callable `nm`.
def xa_be_wasm_thunk_body(nm, mc):
    info = xa_be_wasm_fn_info(nm, mc)
    ptys = nth(1, info)
    n = xa_list_len(ptys)
    rvt = xa_be_wasm_info_rvt(info)
    if al_truthy(xa_be_wasm_variadic_p(nm, mc)):
        a = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_wasm_thunk_var(info, rvt, mc, __th_3)
                        )(xa_obj_wasm_global_set(xa_be_wasm_g_clo(), __th_2))
                )(xa_obj_wasm_local_get(0, __th_1))
        )(None)
        return xa_be_wasm_thunk_ret(rvt, a)
    else:
        a0 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        (
                                                            lambda __th_7:
                                                                (
                                                                    lambda __th_8:
                                                                        (
                                                                            lambda __th_9:
                                                                                (
                                                                                    lambda __th_10:
                                                                                        (
                                                                                            lambda __th_11:
                                                                                                (
                                                                                                    lambda __th_12:
                                                                                                        xa_obj_wasm_global_set(xa_be_wasm_g_clo(), __th_12)
                                                                                                )(xa_obj_wasm_local_get(0, __th_11))
                                                                                        )(xa_obj_wasm_end(__th_10))
                                                                                )(xa_obj_wasm_unreachable(__th_9))
                                                                        )(xa_obj_wasm_call(xa_be_wasm_fidx("rt_err_arity_clo", mc), __th_8))
                                                                )(xa_obj_wasm_op(173, __th_7))
                                                        )(xa_obj_wasm_local_get(2, __th_6))
                                                )(xa_obj_wasm_local_get(0, __th_5))
                                        )(xa_obj_wasm_if(64, __th_4))
                                )(xa_obj_wasm_op(71, __th_3))
                        )(xa_obj_wasm_i32_const(n, __th_2))
                )(xa_obj_wasm_local_get(2, __th_1))
        )(None)
        a1 = xa_be_wasm_thunk_args(ptys, 0, a0)
        if ((not (rvt is None)) and al_num_eq(rvt, 126)):
            return xa_obj_wasm_return_call(nth(0, info), a1)
        else:
            return xa_be_wasm_thunk_ret(rvt, xa_obj_wasm_call(nth(0, info), a1))

# Load thunk arguments argv[i] converted to the callee's parameter valtypes.
def xa_be_wasm_thunk_args(ptys, i, acc):
    if (ptys is None):
        return acc
    else:
        return xa_be_wasm_thunk_args(tail(ptys), al_wrap((i + 1)), xa_be_wasm_conv(126, xa_be_wasm_vt(head(ptys)), xa_obj_wasm_mem(41, 3, al_wrap((8 * i)), xa_obj_wasm_local_get(1, acc))))

# Convert a thunk callee's primary result to the uniform i64 result.
def xa_be_wasm_thunk_ret(rvt, acc):
    if (rvt is None):
        __th_1 = acc
        __th_2 = xa_obj_wasm_i32_const(1, __th_1)
        __th_3 = xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), __th_2)
        return xa_obj_wasm_i64_const(7, __th_3)
    else:
        return xa_be_wasm_conv(rvt, 126, acc)

# The exchange starts at 4 MiB and grows from the linear-memory tail shared with mmap. The 256 MiB
# instance limit includes runtime/heap, static data, and headers. Hosts must refresh views after growth.
# Allocate contiguous, non-moving FFI blocks and return 0 if no range can satisfy a request.
def xa_be_wasm_rt_ffi_routines():
    return [
        [
            sym("routine"),
            "rt_wasm_ffi_take",
            [
                [sym("h"), sym("i64")],
                [sym("sz"), sym("i64")],
                [sym("avail"), sym("i64")],
                [sym("link"), sym("i64")],
                [sym("next"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("u>"), sym("avail"), sym("sz")],
                [
                    sym("let"),
                    [[sym("rem"), sym("i64"), [sym("+"), sym("h"), sym("sz")]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rem")], 0, sym("next")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rem")], 8, [sym("-"), sym("avail"), sym("sz")]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("link")], 0, sym("rem")]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("link")], 0, sym("next")]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("h")], 8, [sym("or"), sym("sz"), 1]],
            [sym("ret"), [sym("+"), sym("h"), 16]]
        ],
        [
            sym("routine"),
            "rt_wasm_ffi_grow",
            [[sym("sz"), sym("i64")], [sym("last"), sym("i64")], [sym("last-link"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("head"), sym("i64"), [sym("sym-addr"), "rt_wasm_ffi_free_head"]],
                    [sym("extent-cell"), sym("i64"), [sym("sym-addr"), "rt_wasm_ffi_extent"]],
                    [sym("extent"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("extent-cell")], 0]],
                    [sym("end"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("extent")], 8]],
                    [sym("mm"), sym("i64"), [sym("sym-addr"), "rt_wasm_mm_brk"]],
                    [sym("brk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mm")], 0]],
                    [sym("h"), sym("i64"), [sym("+"), sym("brk"), 16]],
                    [sym("link"), sym("i64"), sym("last")]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("brk"), sym("end")],
                    [
                        sym("progn"),
                        [sym("set!"), sym("h"), sym("brk")],
                        [
                            sym("if"),
                            [sym("!="), sym("last"), sym("head")],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [sym("+"), sym("last"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("last")], 8]],
                                    sym("brk")
                                ],
                                [sym("progn"), [sym("set!"), sym("h"), sym("last")], [sym("set!"), sym("link"), sym("last-link")]]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("need"), sym("i64"), [sym("and"), [sym("+"), sym("h"), sym("sz"), 65535], -65536]],
                        [sym("top"), sym("i64"), [sym("shl"), [sym("call"), "rt_wasm_memory_size"], 16]]
                    ],
                    [
                        sym("if"),
                        [sym("u>"), sym("need"), sym("top")],
                        [
                            sym("if"),
                            [
                                sym("<"),
                                [sym("call"), "rt_wasm_memory_grow", [sym("shr"), [sym("-"), sym("need"), sym("top")], 16]],
                                0
                            ],
                            [sym("ret"), 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("brk"), sym("end")],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("brk")], 0, sym("extent")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("extent-cell")], 0, sym("brk")],
                            [sym("set!"), sym("extent"), sym("brk")]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("extent")], 8, sym("need")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mm")], 0, sym("need")],
                    [
                        sym("ret"),
                        [
                            sym("call"),
                            "rt_wasm_ffi_take",
                            sym("h"),
                            sym("sz"),
                            [sym("-"), sym("need"), sym("h")],
                            sym("link"),
                            0
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_wasm_ffi_alloc",
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("<="), sym("n"), 0], [sym("set!"), sym("n"), 16]],
            [
                sym("let*"),
                [
                    [sym("sz"), sym("i64"), [sym("+"), [sym("and"), [sym("+"), sym("n"), 15], -16], 16]],
                    [sym("prev"), sym("i64"), [sym("sym-addr"), "rt_wasm_ffi_free_head"]],
                    [sym("prev-link"), sym("i64"), sym("prev")],
                    [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0]]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("let"),
                        [
                            [sym("csz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]],
                            [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]
                        ],
                        [
                            sym("if"),
                            [sym("u>="), sym("csz"), sym("sz")],
                            [
                                sym("ret"),
                                [sym("call"), "rt_wasm_ffi_take", sym("cur"), sym("sz"), sym("csz"), sym("prev"), sym("nxt")]
                            ]
                        ],
                        [sym("set!"), sym("prev-link"), sym("prev")],
                        [sym("set!"), sym("prev"), sym("cur")],
                        [sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                [sym("ret"), [sym("call"), "rt_wasm_ffi_grow", sym("sz"), sym("prev"), sym("prev-link")]]
            ]
        ],
        [
            sym("routine"),
            "rt_wasm_ffi_free",
            [[sym("p"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("base"), sym("i64"), [sym("sym-addr"), "rt_wasm_ffi_base"]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("u<"), sym("p"), [sym("+"), sym("base"), 32]],
                        [sym("!="), [sym("and"), sym("p"), 15], 0]
                    ],
                    [sym("ret")]
                ],
                [sym("if"), [sym("<="), sym("n"), 0], [sym("set!"), sym("n"), 16]],
                [
                    sym("let*"),
                    [
                        [sym("h"), sym("i64"), [sym("-"), sym("p"), 16]],
                        [sym("sz"), sym("i64"), [sym("+"), [sym("and"), [sym("+"), sym("n"), 15], -16], 16]],
                        [sym("end"), sym("i64"), [sym("+"), sym("h"), sym("sz")]],
                        [
                            sym("extent"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_wasm_ffi_extent"]], 0]
                        ],
                        [sym("head"), sym("i64"), [sym("sym-addr"), "rt_wasm_ffi_free_head"]],
                        [sym("prev"), sym("i64"), sym("head")],
                        [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("head")], 0]],
                        [sym("left-sz"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("and"), [sym("!="), sym("extent"), 0], [sym("u<"), sym("h"), [sym("+"), sym("extent"), 16]]],
                        [sym("set!"), sym("extent"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("extent")], 0]]
                    ],
                    [sym("if"), [sym("=="), sym("extent"), 0], [sym("ret")]],
                    [
                        sym("if"),
                        [sym("u>"), sym("end"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("extent")], 8]],
                        [sym("ret")]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("h")], 8], [sym("or"), sym("sz"), 1]],
                        [sym("ret")]
                    ],
                    [
                        sym("while"),
                        [sym("and"), [sym("!="), sym("cur"), 0], [sym("u<"), sym("cur"), sym("h")]],
                        [sym("set!"), sym("prev"), sym("cur")],
                        [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("cur"), 0], [sym("u>"), sym("end"), sym("cur")]],
                        [sym("ret")]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("prev"), sym("head")],
                        [
                            sym("progn"),
                            [sym("set!"), sym("left-sz"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("prev")], 8]],
                            [sym("if"), [sym("u>"), [sym("+"), sym("prev"), sym("left-sz")], sym("h")], [sym("ret")]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("end"), sym("cur")],
                        [
                            sym("progn"),
                            [
                                sym("set!"),
                                sym("sz"),
                                [sym("+"), sym("sz"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                            ],
                            [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("prev"), sym("head")],
                            [sym("=="), [sym("+"), sym("prev"), sym("left-sz")], sym("h")]
                        ],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("h")], 8, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 8, [sym("+"), sym("left-sz"), sym("sz")]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0, sym("cur")]
                        ],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("h")], 8, sym("sz")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("h")], 0, sym("cur")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0, sym("h")]
                        ]
                    ],
                    [sym("ret")]
                ]
            ]
        ]
    ]

# A minimal framed function context for generated code with np params and n GC slots.
def xa_be_wasm_gen_fx(np, n):
    __th_1 = {}
    __th_2 = xa_be_wasm_mput("name", "__wasm_gen", __th_1)
    __th_3 = xa_be_wasm_mput("loc", {}, __th_2)
    __th_4 = xa_be_wasm_mput("lvt", {}, __th_3)
    __th_5 = xa_be_wasm_mput("ta", np, __th_4)
    __th_6 = xa_be_wasm_mput("tb", al_wrap((np + 1)), __th_5)
    __th_7 = xa_be_wasm_mput("tc", al_wrap((np + 2)), __th_6)
    __th_8 = xa_be_wasm_mput("tf", al_wrap((np + 3)), __th_7)
    __th_9 = xa_be_wasm_mput("tf2", al_wrap((np + 4)), __th_8)
    __th_10 = xa_be_wasm_mput("tg", al_wrap((np + 5)), __th_9)
    __th_11 = xa_be_wasm_mput("tg2", al_wrap((np + 6)), __th_10)
    __th_12 = xa_be_wasm_mput("ti", al_wrap((np + 7)), __th_11)
    __th_13 = xa_be_wasm_mput("ti2", al_wrap((np + 8)), __th_12)
    __th_14 = xa_be_wasm_mput("tpc", al_wrap((np + 9)), __th_13)
    __th_15 = xa_be_wasm_mput("tsb", al_wrap((np + 10)), __th_14)
    __th_16 = xa_be_wasm_mput("tlow", al_wrap((np + 11)), __th_15)
    __th_17 = xa_be_wasm_mput("tprev", al_wrap((np + 12)), __th_16)
    __th_18 = xa_be_wasm_mput("slots", {}, __th_17)
    __th_19 = xa_be_wasm_mput("K", n, __th_18)
    __th_20 = xa_be_wasm_mput("S", 0, __th_19)
    __th_21 = xa_be_wasm_mput("N", n, __th_20)
    __th_22 = xa_be_wasm_mput("R", 0, __th_21)
    __th_23 = xa_be_wasm_mput("framed", True, __th_22)
    return xa_be_wasm_mput("res", None, __th_23)

# Local valtypes of a generated function context (the 13 standard temps).
def xa_be_wasm_gen_locals():
    return [126, 126, 126, 124, 124, 125, 125, 127, 127, 127, 127, 127, 126]

# Push frame slot k's value.
def xa_be_wasm_slot_get(k, fx, acc):
    return xa_obj_wasm_mem(41, 3, al_wrap((8 * k)), xa_obj_wasm_local_get(fx.get("tsb"), acc))

# Store the i64 produced by `push-rev` (a reversed fragment) into frame slot k.
def xa_be_wasm_slot_put(k, push_rev, fx, acc):
    return xa_obj_wasm_mem(
        55,
        3,
        al_wrap((8 * k)),
        xa_be_wasm_acc_append(push_rev, xa_obj_wasm_local_get(fx.get("tsb"), acc))
    )

# Pre-intern every symbol, BigInt and string a quoted literal mentions (so startup init sees final tables).
def xa_be_wasm_q_intern(qv, mc):
    if (qv is None):
        return mc
    elif symbolp(qv):
        if al_equal(string_downcase(str(qv)), "t"):
            return mc
        else:
            return map_put(mc, "cmod", tail(xa_cmod_intern_sym(string_downcase(str(qv)), mc.get("cmod"))))
    elif (numberp(qv) and (not f64p(qv)) and (not al_truthy(xa_be_a64_fixnum_fits(qv)))):
        return map_put(mc, "cmod", tail(xa_cmod_intern_big(number_to_string(qv), mc.get("cmod"))))
    elif pairp(qv):
        return xa_be_wasm_q_intern_list(qv, mc)
    else:
        return mc

# Pre-intern each element of a quoted list spine (and its dotted tail).
def xa_be_wasm_q_intern_list(xs, mc):
    if (xs is None):
        return mc
    elif pairp(xs):
        return xa_be_wasm_q_intern_list(tail(xs), xa_be_wasm_q_intern(head(xs), mc))
    else:
        return xa_be_wasm_q_intern(xs, mc)

# Pre-intern all quotes of the cmod.
def xa_be_wasm_q_intern_all(quos, mc):
    if (quos is None):
        return mc
    else:
        return xa_be_wasm_q_intern_all(tail(quos), xa_be_wasm_q_intern(tail(head(quos)), mc))

# Schedule reversed list elements without consuming one shadow slot per spine node.
def xa_be_wasm_q_pairs(elems, d, tasks):
    if (elems is None):
        return tasks
    else:
        return xa_be_wasm_q_pairs(tail(elems), d, cons([sym("visit"), al_wrap((d + 1)), head(elems)], cons([sym("pair"), d, None], tasks)))

# Schedule vector elements into consecutive, GC-visible shadow slots.
def xa_be_wasm_q_vector(rev, k, tasks):
    if (rev is None):
        return tasks
    else:
        return xa_be_wasm_q_vector(tail(rev), al_wrap((k - 1)), cons([sym("visit"), k, head(rev)], tasks))

# Emit an atomic quote value; compound values are handled by the worklist.
def xa_be_wasm_q_atom(qv, mc):
    if (qv is None):
        return cons(xa_obj_wasm_i64_const(7, None), mc)
    elif stringp(qv):
        return xa_be_wasm_str_const(qv, mc, None)
    elif symbolp(qv):
        return xa_be_wasm_sym_const(str(qv), mc, None)
    elif f64p(qv):
        return xa_be_wasm_static_f64_box(xa_be_a64_f64_to_bits(qv), mc, None)
    elif numberp(qv):
        return xa_be_wasm_int_val(qv, mc, None)
    else:
        raise RuntimeError(("unsupported on wasm32: quoted literal " + format_sexp(qv)))

# Construct quote objects in postorder, leaving every intermediate rooted across calls.
def xa_be_wasm_q_work(tasks, fx, mc, acc):
    if (tasks is None):
        return cons(acc, mc)
    else:
        op = nth(0, head(tasks))
        d = nth(1, head(tasks))
        rest = tail(tasks)
        qv = nth(2, head(tasks))
        if al_eq(op, sym("pair")):
            call = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    xa_obj_wasm_call(xa_be_wasm_fidx("rt_b_cons", mc), __th_3)
                            )(xa_be_wasm_slot_get(d, fx, __th_2))
                    )(xa_be_wasm_slot_get(al_wrap((d + 1)), fx, __th_1))
            )(None)
            return xa_be_wasm_q_work(rest, fx, mc, xa_be_wasm_slot_put(d, call, fx, acc))
        elif al_eq(op, sym("map")):
            call = xa_obj_wasm_call(
                xa_be_wasm_fidx("rt_b_map_from_pairs", mc),
                xa_be_wasm_slot_get(al_wrap((d + 1)), fx, None)
            )
            return xa_be_wasm_q_work(rest, fx, mc, xa_be_wasm_slot_put(d, call, fx, acc))
        elif al_eq(op, sym("vec")):
            call = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (
                                                        lambda __th_6:
                                                            xa_obj_wasm_call(xa_be_wasm_fidx("rt_b_vec", mc), __th_6)
                                                    )(xa_obj_wasm_op(173, __th_5))
                                            )(xa_obj_wasm_op(106, __th_4))
                                    )(xa_obj_wasm_i32_const(al_wrap((8 * al_wrap((d + 1)))), __th_3))
                            )(xa_obj_wasm_local_get(fx.get("tsb"), __th_2))
                    )(xa_obj_wasm_i64_const(qv, __th_1))
            )(None)
            return xa_be_wasm_q_work(rest, fx, mc, xa_be_wasm_slot_put(d, call, fx, acc))
        elif (d >= fx.get("N")):
            raise RuntimeError("unsupported on wasm32: quoted literal exceeds startup shadow slots")
        elif (pairp(qv) and al_eq(head(qv), sym("__xa_vec_lit"))):
            n = xa_list_len(tail(qv))
            if (al_wrap((d + n)) >= fx.get("N")):
                raise RuntimeError("unsupported on wasm32: quoted vector exceeds startup shadow slots")
            else:
                return xa_be_wasm_q_work(xa_be_wasm_q_vector(reverse(tail(qv)), al_wrap((d + n)), cons([sym("vec"), d, n], rest)), fx, mc, acc)
        elif (pairp(qv) and al_eq(head(qv), sym("__xa_map_lit"))):
            return xa_be_wasm_q_work(cons([sym("visit"), al_wrap((d + 1)), tail(qv)], cons([sym("map"), d, None], rest)), fx, mc, acc)
        elif pairp(qv):
            sp = xa_qpair_split(qv, None)
            return xa_be_wasm_q_work(cons([sym("visit"), d, tail(sp)], xa_be_wasm_q_pairs(reverse(head(sp)), d, rest)), fx, mc, acc)
        else:
            r = xa_be_wasm_q_atom(qv, mc)
            return xa_be_wasm_q_work(rest, fx, tail(r), xa_be_wasm_slot_put(d, head(r), fx, acc))

# Build a quoted value into one slot, using higher slots as rooted scratch.
def xa_be_wasm_qbuild(qv, d, fx, mc, acc):
    return xa_be_wasm_q_work([[sym("visit"), d, qv]], fx, mc, acc)

# Emit symbol interning for every module symbol (xsym_N = rt_intern_buf(xsymn_N, len)).
def xa_be_wasm_init_syms(symord, mc, acc):
    if (symord is None):
        return acc
    else:
        ent = head(symord)
        cm = mc.get("cmod")
        slbl = xa_obj_sym("xsym_", head(ent), cm)
        nlbl = xa_obj_sym("xsymn_", head(ent), cm)
        return xa_be_wasm_init_syms(tail(symord), mc, (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                xa_obj_wasm_mem(55, 3, 0, __th_5)
                                        )(xa_obj_wasm_call(xa_be_wasm_fidx("rt_intern_buf", mc), __th_4))
                                )(xa_obj_wasm_i64_const(al_len(tail(ent)), __th_3))
                        )(xa_be_wasm_addr64(nlbl, 0, __th_2))
                )(xa_be_wasm_addr32(slbl, 0, __th_1))
        )(acc))

# Emit BigInt literal parsing (xbig_N = rt_cstr_to_num(xbign_N, len)).
def xa_be_wasm_init_bigs(bigord, mc, acc):
    if (bigord is None):
        return acc
    else:
        ent = head(bigord)
        cm = mc.get("cmod")
        blbl = xa_obj_sym("xbig_", head(ent), cm)
        nlbl = xa_obj_sym("xbign_", head(ent), cm)
        return xa_be_wasm_init_bigs(tail(bigord), mc, (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                xa_obj_wasm_mem(55, 3, 0, __th_5)
                                        )(xa_obj_wasm_call(xa_be_wasm_fidx("rt_cstr_to_num", mc), __th_4))
                                )(xa_obj_wasm_i64_const(al_len(tail(ent)), __th_3))
                        )(xa_be_wasm_addr64(nlbl, 0, __th_2))
                )(xa_be_wasm_addr32(blbl, 0, __th_1))
        )(acc))

# Emit construction of every quoted aggregate into its xq_N slot.
def xa_be_wasm_init_quotes(quos, fx, mc, acc):
    if (quos is None):
        return cons(acc, mc)
    else:
        ent = head(quos)
        r = xa_be_wasm_qbuild(tail(ent), 0, fx, mc, acc)
        lbl = xa_obj_sym("xq_", head(ent), tail(r).get("cmod"))
        a1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (lambda __th_3: xa_obj_wasm_mem(55, 3, 0, __th_3))(xa_be_wasm_slot_get(0, fx, __th_2))
                )(xa_be_wasm_addr32(lbl, 0, __th_1))
        )(head(r))
        return xa_be_wasm_init_quotes(tail(quos), fx, tail(r), a1)

# Generate xa_init_program: symbols, BigInts, quotes, then top-level forms. Returns (record . mc).
def xa_be_wasm_gen_init_program(top_fn, mc0):
    mc = xa_be_wasm_q_intern_all(xa_cmod_xcmquos(mc0.get("cmod")), mc0)
    cm = mc.get("cmod")
    fx = xa_be_wasm_gen_fx(0, 256)
    a0 = xa_be_wasm_pro(fx, mc, None)
    a1 = xa_be_wasm_init_syms(reverse(xa_cmod_xcmsymord(cm)), mc, a0)
    a2 = xa_be_wasm_init_bigs(reverse(xa_cmod_xcmbigord(cm)), mc, a1)
    r3 = xa_be_wasm_init_quotes(reverse(xa_cmod_xcmquos(cm)), fx, mc, a2)
    mc3 = tail(r3)
    has_top = (
        al_bool((not (xa_cmod_xcmtops(mc3.get("cmod")) is None))) and
        al_bool((not (xa_be_wasm_fn_info(top_fn, mc3) is None)))
    )
    a4 = (
        (
            lambda a:
                (a if (xa_be_wasm_info_rvt(xa_be_wasm_fn_info(top_fn, mc3)) is None) else xa_obj_wasm_drop(a))
        )(xa_obj_wasm_call(xa_be_wasm_fidx(top_fn, mc3), head(r3)))
        if al_truthy(has_top)
        else head(r3)
    )
    a5 = xa_be_wasm_epi(fx, a4)
    return cons(["xa_init_program", None, None, xa_be_wasm_gen_locals(), a5], mc3)

# Generate the one-time runtime initializer (TC, shadow stack, heap via rt_init_main_tc with the --gc-size nursery
# recorded in mc, program init).
def xa_be_wasm_gen_rt_init(mc):
    tc = xa_be_wasm_tc_base()
    a = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            (
                                                                                                lambda __th_12:
                                                                                                    (
                                                                                                        lambda __th_13:
                                                                                                            (
                                                                                                                lambda __th_14:
                                                                                                                    (
                                                                                                                        lambda __th_15:
                                                                                                                            (
                                                                                                                                lambda __th_16:
                                                                                                                                    (
                                                                                                                                        lambda __th_17:
                                                                                                                                            (
                                                                                                                                                lambda __th_18:
                                                                                                                                                    (
                                                                                                                                                        lambda __th_19:
                                                                                                                                                            (
                                                                                                                                                                lambda __th_20:
                                                                                                                                                                    (
                                                                                                                                                                        lambda __th_21:
                                                                                                                                                                            (
                                                                                                                                                                                lambda __th_22:
                                                                                                                                                                                    (
                                                                                                                                                                                        lambda __th_23:
                                                                                                                                                                                            (
                                                                                                                                                                                                lambda __th_24:
                                                                                                                                                                                                    (
                                                                                                                                                                                                        lambda __th_25:
                                                                                                                                                                                                            (
                                                                                                                                                                                                                lambda __th_26:
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        lambda __th_27:
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                lambda __th_28:
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        lambda __th_29:
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                lambda __th_30:
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        lambda __th_31:
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                lambda __th_32:
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        lambda __th_33:
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                lambda __th_34:
                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                        lambda __th_35:
                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                lambda __th_36:
                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                        lambda __th_37:
                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                lambda __th_38:
                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                        lambda __th_39:
                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                lambda __th_40:
                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                        lambda __th_41:
                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                lambda __th_42:
                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                        lambda __th_43:
                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                lambda __th_44:
                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                        lambda __th_45:
                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                lambda __th_46:
                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_47:
                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_48:
                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_49:
                                                                                                                                                                                                                                                                                                                                                                                                            (lambda __th_50: xa_obj_wasm_end(__th_50))(xa_obj_wasm_rethrow(0, __th_49))
                                                                                                                                                                                                                                                                                                                                                                                                    )(xa_obj_wasm_global_set(xa_be_wasm_g_inited(), __th_48))
                                                                                                                                                                                                                                                                                                                                                                                            )(xa_obj_wasm_i32_const(-1, __th_47))
                                                                                                                                                                                                                                                                                                                                                                                    )(xa_obj_wasm_catch_all(__th_46))
                                                                                                                                                                                                                                                                                                                                                                            )(xa_obj_wasm_global_set(xa_be_wasm_g_inited(), __th_45))
                                                                                                                                                                                                                                                                                                                                                                    )(xa_obj_wasm_i32_const(2, __th_44))
                                                                                                                                                                                                                                                                                                                                                            )(xa_obj_wasm_call(xa_be_wasm_fidx("xa_init_program", mc), __th_43))
                                                                                                                                                                                                                                                                                                                                                    )(xa_obj_wasm_call(xa_be_wasm_fidx("rt_init_main_tc", mc), __th_42))
                                                                                                                                                                                                                                                                                                                                            )(xa_obj_wasm_i64_const(xa_be_wasm_mg(mc, "nursery"), __th_41))
                                                                                                                                                                                                                                                                                                                                    )(xa_obj_wasm_i64_const(0, __th_40))
                                                                                                                                                                                                                                                                                                                            )(xa_obj_wasm_i64_const(0, __th_39))
                                                                                                                                                                                                                                                                                                                    )(xa_obj_wasm_global_set(xa_be_wasm_g_fp(), __th_38))
                                                                                                                                                                                                                                                                                                            )(xa_obj_wasm_i64_const(0, __th_37))
                                                                                                                                                                                                                                                                                                    )(xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), __th_36))
                                                                                                                                                                                                                                                                                            )(xa_obj_wasm_i64_const(xa_be_wasm_shadow_hi(), __th_35))
                                                                                                                                                                                                                                                                                    )(xa_obj_wasm_mem(55, 3, 8, __th_34))
                                                                                                                                                                                                                                                                            )(xa_obj_wasm_i64_const((xa_be_wasm_ffi_size() - 16), __th_33))
                                                                                                                                                                                                                                                                    )(xa_be_wasm_addr32("rt_wasm_ffi_base", 16, __th_32))
                                                                                                                                                                                                                                                            )(xa_obj_wasm_mem(55, 3, 0, __th_31))
                                                                                                                                                                                                                                                    )(xa_be_wasm_addr64("rt_wasm_ffi_base", 16, __th_30))
                                                                                                                                                                                                                                            )(xa_be_wasm_addr32("rt_wasm_ffi_free_head", 0, __th_29))
                                                                                                                                                                                                                                    )(xa_obj_wasm_mem(55, 3, 8, __th_28))
                                                                                                                                                                                                                            )(xa_be_wasm_addr64("rt_wasm_ffi_limit", 0, __th_27))
                                                                                                                                                                                                                    )(xa_be_wasm_addr32("rt_wasm_ffi_base", 0, __th_26))
                                                                                                                                                                                                            )(xa_obj_wasm_mem(55, 3, 0, __th_25))
                                                                                                                                                                                                    )(xa_be_wasm_addr64("rt_wasm_ffi_base", 0, __th_24))
                                                                                                                                                                                            )(xa_be_wasm_addr32("rt_wasm_ffi_extent", 0, __th_23))
                                                                                                                                                                                    )(xa_obj_wasm_mem(55, 3, 0, __th_22))
                                                                                                                                                                            )(xa_be_wasm_addr64("rt_wasm_mmap_base", 0, __th_21))
                                                                                                                                                                    )(xa_be_wasm_addr32("rt_wasm_mm_brk", 0, __th_20))
                                                                                                                                                            )(xa_obj_wasm_mem(55, 3, 0, __th_19))
                                                                                                                                                    )(xa_obj_wasm_i64_const(266240, __th_18))
                                                                                                                                            )(xa_obj_wasm_i32_const((tc + 504), __th_17))
                                                                                                                                    )(xa_obj_wasm_mem(55, 3, 0, __th_16))
                                                                                                                            )(xa_obj_wasm_i64_const(tc, __th_15))
                                                                                                                    )(xa_obj_wasm_i32_const(tc, __th_14))
                                                                                                            )(xa_obj_wasm_try(64, __th_13))
                                                                                                    )(xa_obj_wasm_global_set(xa_be_wasm_g_inited(), __th_12))
                                                                                            )(xa_obj_wasm_i32_const(1, __th_11))
                                                                                    )(xa_obj_wasm_end(__th_10))
                                                                            )(xa_obj_wasm_throw(xa_be_wasm_exit_tag(), __th_9))
                                                                    )(xa_obj_wasm_if(64, __th_8))
                                                            )(xa_obj_wasm_global_get(xa_be_wasm_g_inited(), __th_7))
                                                    )(xa_obj_wasm_end(__th_6))
                                            )(xa_obj_wasm_return(__th_5))
                                    )(xa_obj_wasm_if(64, __th_4))
                            )(xa_obj_wasm_op(70, __th_3))
                    )(xa_obj_wasm_i32_const(2, __th_2))
            )(xa_obj_wasm_global_get(xa_be_wasm_g_inited(), __th_1))
    )(None)
    return ["__wasm_rt_init", None, None, None, a]

# Enter wasm from the host: when the in-wasm flag is still set, an uncatchable trap killed the previous activation, so
# rt_wasm_reset_state recovers its shadow stack, arenas and FFI buffers first; then mark wasm code as running.
def xa_be_wasm_enter(mc, acc):
    __th_1 = acc
    __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_act(), __th_1)
    __th_3 = xa_obj_wasm_if(64, __th_2)
    __th_4 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_reset_state", mc), __th_3)
    __th_5 = xa_obj_wasm_end(__th_4)
    __th_6 = xa_obj_wasm_i32_const(1, __th_5)
    return xa_obj_wasm_global_set(xa_be_wasm_g_act(), __th_6)

# Leave wasm for the host: clear the in-wasm flag.
def xa_be_wasm_leave(acc):
    return xa_obj_wasm_global_set(xa_be_wasm_g_act(), xa_obj_wasm_i32_const(0, acc))

# Save the activation state into six i64 locals from sv: $ssp, $fp, the with-arena depth, the FFI cleanup list head,
# the c-str scratch top and the host import record ($imp_rec).
def xa_be_wasm_save_state(sv, acc):
    __th_1 = acc
    __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_ssp(), __th_1)
    __th_3 = xa_obj_wasm_local_set(sv, __th_2)
    __th_4 = xa_obj_wasm_global_get(xa_be_wasm_g_fp(), __th_3)
    __th_5 = xa_obj_wasm_local_set(al_wrap((sv + 1)), __th_4)
    __th_6 = xa_obj_wasm_i32_const(xa_be_wasm_tc_arena_depth(), __th_5)
    __th_7 = xa_obj_wasm_mem(41, 3, 0, __th_6)
    __th_8 = xa_obj_wasm_local_set(al_wrap((sv + 2)), __th_7)
    __th_9 = xa_obj_wasm_i32_const(xa_be_wasm_tc_ffi_top(), __th_8)
    __th_10 = xa_obj_wasm_mem(41, 3, 0, __th_9)
    __th_11 = xa_obj_wasm_local_set(al_wrap((sv + 3)), __th_10)
    __th_12 = xa_obj_wasm_i32_const(xa_be_wasm_tc_cstr_top(), __th_11)
    __th_13 = xa_obj_wasm_mem(41, 3, 0, __th_12)
    __th_14 = xa_obj_wasm_local_set(al_wrap((sv + 4)), __th_13)
    __th_15 = xa_obj_wasm_global_get(xa_be_wasm_g_imp_rec(), __th_14)
    return xa_obj_wasm_local_set(al_wrap((sv + 5)), __th_15)

# Restore the state xa-be-wasm-save-state stored at sv (stack-neutral, so a pending result stays on the stack).
def xa_be_wasm_restore_state(sv, mc, acc):
    __th_1 = acc
    __th_2 = xa_obj_wasm_local_get(sv, __th_1)
    __th_3 = xa_obj_wasm_local_get(al_wrap((sv + 1)), __th_2)
    __th_4 = xa_obj_wasm_local_get(al_wrap((sv + 2)), __th_3)
    __th_5 = xa_obj_wasm_local_get(al_wrap((sv + 3)), __th_4)
    __th_6 = xa_obj_wasm_local_get(al_wrap((sv + 4)), __th_5)
    __th_7 = xa_obj_wasm_local_get(al_wrap((sv + 5)), __th_6)
    return xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_restore_state", mc), __th_7)

# Wasm valtypes of the six saved-state locals of an export-c wrapper or the entry point.
def xa_be_wasm_state_locals():
    return [126, 126, 126, 126, 126, 126]

# Generate the standalone entry: init + entry function, exit code from a fixnum result, exit-tag catch. Like an
# export-c wrapper it follows the activation protocol, so exports called later start from clean state even after
# the program exited through the exit tag, a host exception (catch_all) or an uncatchable trap.
def xa_be_wasm_gen_main(entry, mc):
    scr = xa_be_wasm_scratch()
    wasi = mc.get("wasi")
    sv = (2 if al_truthy(wasi) else 1)
    einfo = (None if (entry is None) else xa_be_wasm_fn_info(entry, mc))
    _ = (
        raise_err(("unsupported on wasm32: entry function requires arguments: " + entry))
        if (pairp(einfo) and pairp(nth(1, einfo)))
        else True
    )
    call_entry = (xa_obj_wasm_i64_const(7, None) if (einfo is None) else (xa_obj_wasm_i64_const(7, xa_obj_wasm_call(nth(0, einfo), None)) if (xa_be_wasm_info_rvt(einfo) is None) else xa_be_wasm_conv(xa_be_wasm_info_rvt(einfo), 126, xa_obj_wasm_call(nth(0, einfo), None))))
    a0 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            (
                                                                                                lambda __th_12:
                                                                                                    (
                                                                                                        lambda __th_13:
                                                                                                            (
                                                                                                                lambda __th_14:
                                                                                                                    (
                                                                                                                        lambda __th_15:
                                                                                                                            (
                                                                                                                                lambda __th_16:
                                                                                                                                    (
                                                                                                                                        lambda __th_17:
                                                                                                                                            (
                                                                                                                                                lambda __th_18:
                                                                                                                                                    (
                                                                                                                                                        lambda __th_19:
                                                                                                                                                            (
                                                                                                                                                                lambda __th_20:
                                                                                                                                                                    (
                                                                                                                                                                        lambda __th_21:
                                                                                                                                                                            (
                                                                                                                                                                                lambda __th_22:
                                                                                                                                                                                    (
                                                                                                                                                                                        lambda __th_23:
                                                                                                                                                                                            (
                                                                                                                                                                                                lambda __th_24:
                                                                                                                                                                                                    (
                                                                                                                                                                                                        lambda __th_25:
                                                                                                                                                                                                            (
                                                                                                                                                                                                                lambda __th_26:
                                                                                                                                                                                                                    (lambda __th_27: xa_be_wasm_leave(__th_27))(xa_be_wasm_restore_state(sv, mc, __th_26))
                                                                                                                                                                                                            )(xa_obj_wasm_end(__th_25))
                                                                                                                                                                                                    )(xa_obj_wasm_rethrow(0, __th_24))
                                                                                                                                                                                            )(xa_be_wasm_leave(__th_23))
                                                                                                                                                                                    )(xa_be_wasm_restore_state(sv, mc, __th_22))
                                                                                                                                                                            )(xa_obj_wasm_catch_all(__th_21))
                                                                                                                                                                    )(xa_obj_wasm_mem(40, 2, 0, __th_20))
                                                                                                                                                            )(xa_obj_wasm_i32_const((scr + 8), __th_19))
                                                                                                                                                    )(xa_obj_wasm_catch(xa_be_wasm_exit_tag(), __th_18))
                                                                                                                                            )(xa_obj_wasm_end(__th_17))
                                                                                                                                    )(xa_obj_wasm_i32_const(0, __th_16))
                                                                                                                            )(xa_obj_wasm_else(__th_15))
                                                                                                                    )(xa_obj_wasm_op(167, __th_14))
                                                                                                            )(xa_obj_wasm_op(135, __th_13))
                                                                                                    )(xa_obj_wasm_i64_const(3, __th_12))
                                                                                            )(xa_obj_wasm_local_get(0, __th_11))
                                                                                    )(xa_obj_wasm_if(127, __th_10))
                                                                            )(xa_obj_wasm_op(80, __th_9))
                                                                    )(xa_obj_wasm_op(131, __th_8))
                                                            )(xa_obj_wasm_i64_const(7, __th_7))
                                                    )(xa_obj_wasm_local_tee(0, __th_6))
                                            )(xa_be_wasm_acc_append(call_entry, __th_5))
                                    )(xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_rt_init", mc), __th_4))
                            )(xa_obj_wasm_try(127, __th_3))
                    )(xa_be_wasm_save_state(sv, __th_2))
            )(xa_be_wasm_enter(mc, __th_1))
    )(None)
    if al_truthy(wasi):
        return [
            "_start",
            None,
            None,
            xa_append_fast([126, 127], xa_be_wasm_state_locals()),
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    xa_obj_wasm_end(__th_5)
                                            )(xa_obj_wasm_call(xa_be_wasm_fidx("wasi_proc_exit", mc), __th_4))
                                    )(xa_obj_wasm_local_get(1, __th_3))
                            )(xa_obj_wasm_if(64, __th_2))
                    )(xa_obj_wasm_local_tee(1, __th_1))
            )(a0)
        ]
    else:
        return ["main", None, [127], cons(126, xa_be_wasm_state_locals()), a0]

# Runtime routine converting an FFI parameter of type ty (wasm valtype already on stack) into a val; a bool keeps only
# its C ABI low byte (as the native movzbq / ldrb loads do), so dirty upper bits never read as true.
def xa_be_wasm_ffi_in(ty, mc, acc):
    s = str(ty)
    if (al_equal(s, "i64") or al_equal(s, "int")):
        return xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_i64_to_val", mc), acc)
    elif al_equal(s, "u64"):
        return xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_u64_to_val", mc), acc)
    elif al_equal(s, "i32"):
        return xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_i64_to_val", mc), cons(172, acc))
    elif (al_equal(s, "u32") or al_equal(s, "c-ptr")):
        return xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_u64_to_val", mc), cons(173, acc))
    elif al_equal(s, "bool"):
        __th_1 = acc
        __th_2 = xa_obj_wasm_i32_const(255, __th_1)
        __th_3 = cons(113, __th_2)
        __th_4 = cons(173, __th_3)
        return xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_bool_to_val", mc), __th_4)
    elif al_equal(s, "f64"):
        return xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_box_f64", mc), acc)
    elif al_equal(s, "f32"):
        return xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_box_f64", mc), cons(187, acc))
    elif al_equal(s, "c-str"):
        return xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_cstr_to_val", mc), cons(173, acc))
    else:
        raise RuntimeError(("unsupported on wasm32: export-c parameter type " + s))

# Convert the val on the stack to an FFI result of type ty (wasm valtype), or drop for void.
def xa_be_wasm_ffi_out(ty, mc, acc):
    s = str(ty)
    if (al_equal(s, "i64") or al_equal(s, "int")):
        return xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_i64", mc), acc)
    elif al_equal(s, "u64"):
        return xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_u64", mc), acc)
    elif al_equal(s, "i32"):
        return cons(167, xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_i32", mc), acc))
    elif al_equal(s, "u32"):
        return cons(167, xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_u32", mc), acc))
    elif al_equal(s, "c-ptr"):
        return cons(167, xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_u32", mc), acc))
    elif al_equal(s, "bool"):
        return cons(167, xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_bool", mc), acc))
    elif al_equal(s, "f64"):
        return xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_f64", mc), acc)
    elif al_equal(s, "f32"):
        return xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_f32", mc), acc)
    elif al_equal(s, "void"):
        return xa_obj_wasm_drop(acc)
    elif al_equal(s, "c-str"):
        raise RuntimeError("unsupported on wasm32: export-c returning c-str (moving-heap pointers never cross wasm exports)")
    else:
        raise RuntimeError(("unsupported on wasm32: export-c result type " + s))

# Zero/sentinel value of an FFI result valtype for error returns.
def xa_be_wasm_ffi_zero(ty, acc):
    vt = xa_be_wasm_ffi_vt(ty)
    s = str(ty)
    if al_equal(s, "void"):
        return acc
    elif al_num_eq(vt, 126):
        return xa_obj_wasm_i64_const(0, acc)
    elif al_num_eq(vt, 124):
        return xa_obj_wasm_f64_const_bits(0, acc)
    elif al_num_eq(vt, 125):
        return xa_obj_wasm_f32_const_bits(0, acc)
    else:
        return xa_obj_wasm_i32_const(0, acc)

# Convert each export parameter into a val stored in frame slot i.
def xa_be_wasm_exp_params(ps, i, fx, mc, acc):
    if (ps is None):
        return acc
    else:
        return xa_be_wasm_exp_params(tail(ps), al_wrap((i + 1)), fx, mc, xa_be_wasm_slot_put(i, xa_be_wasm_ffi_in(tail(head(ps)), mc, xa_obj_wasm_local_get(i, None)), fx, acc))

# Push frame slots 0..n-1.
def xa_be_wasm_push_slots(i, n, fx, acc):
    if (i >= n):
        return acc
    else:
        return xa_be_wasm_push_slots(al_wrap((i + 1)), n, fx, xa_be_wasm_slot_get(i, fx, acc))

# Generate one export-c wrapper: recover from a trapped previous activation, init, marshal params into GC slots, call,
# marshal the result. Every exit (return, the exit tag of an Alien error, or a host exception through catch_all)
# restores the entry shadow stack, arena depth, FFI cleanup list and c-str scratch top, so a failed call leaks nothing.
def xa_be_wasm_gen_export(d, mc):
    csym = xa_ffi_exp_c_sym(d)
    afn = xa_ffi_exp_alien_fn(d)
    ps = xa_ffi_exp_params(d)
    ret = xa_ffi_exp_ret(d)
    np = xa_list_len(ps)
    pvts = xa_be_wasm_ffi_pvts(ps, None)
    rvt = (None if al_equal(str(ret), "void") else xa_be_wasm_ffi_vt(ret))
    info = xa_be_wasm_fn_info(afn, mc)
    _ = (raise_err(("xa-be-wasm: export-c target not found: " + str(afn))) if (info is None) else True)
    fx = xa_be_wasm_gen_fx(np, (np if (np > 0) else 1))
    sv = al_wrap((np + 13))
    bt = (64 if (rvt is None) else rvt)
    call = (
        lambda a:
            (
                xa_obj_wasm_i64_const(7, a)
                if (xa_be_wasm_info_rvt(info) is None)
                else xa_be_wasm_conv(xa_be_wasm_info_rvt(info), 126, a)
            )
    )(xa_obj_wasm_call(nth(0, info), xa_be_wasm_push_slots(0, np, fx, None)))
    a0 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            (
                                                                                                lambda __th_12:
                                                                                                    (
                                                                                                        lambda __th_13:
                                                                                                            (
                                                                                                                lambda __th_14:
                                                                                                                    (
                                                                                                                        lambda __th_15:
                                                                                                                            (
                                                                                                                                lambda __th_16:
                                                                                                                                    (
                                                                                                                                        lambda __th_17:
                                                                                                                                            (
                                                                                                                                                lambda __th_18:
                                                                                                                                                    (
                                                                                                                                                        lambda __th_19:
                                                                                                                                                            (
                                                                                                                                                                lambda __th_20:
                                                                                                                                                                    (
                                                                                                                                                                        lambda __th_21:
                                                                                                                                                                            (
                                                                                                                                                                                lambda __th_22:
                                                                                                                                                                                    (lambda __th_23: xa_be_wasm_leave(__th_23))(xa_be_wasm_restore_state(sv, mc, __th_22))
                                                                                                                                                                            )(xa_obj_wasm_end(__th_21))
                                                                                                                                                                    )(xa_obj_wasm_rethrow(0, __th_20))
                                                                                                                                                            )(xa_be_wasm_leave(__th_19))
                                                                                                                                                    )(xa_be_wasm_restore_state(sv, mc, __th_18))
                                                                                                                                            )(xa_obj_wasm_catch_all(__th_17))
                                                                                                                                    )(xa_be_wasm_ffi_zero(ret, __th_16))
                                                                                                                            )(xa_obj_wasm_catch(xa_be_wasm_exit_tag(), __th_15))
                                                                                                                    )(xa_be_wasm_ffi_out(ret, mc, __th_14))
                                                                                                            )(xa_be_wasm_acc_append(call, __th_13))
                                                                                                    )(xa_be_wasm_exp_params(ps, 0, fx, mc, __th_12))
                                                                                            )(xa_be_wasm_pro(fx, mc, __th_11))
                                                                                    )(xa_obj_wasm_mem(58, 0, 0, __th_10))
                                                                            )(xa_obj_wasm_i32_const(0, __th_9))
                                                                    )(xa_obj_wasm_i32_const(xa_be_wasm_lasterr(), __th_8))
                                                            )(xa_obj_wasm_mem(54, 2, 0, __th_7))
                                                    )(xa_obj_wasm_i32_const(0, __th_6))
                                            )(xa_obj_wasm_i32_const((xa_be_wasm_scratch() + 24), __th_5))
                                    )(xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_rt_init", mc), __th_4))
                            )(xa_obj_wasm_try(bt, __th_3))
                    )(xa_be_wasm_save_state(sv, __th_2))
            )(xa_be_wasm_enter(mc, __th_1))
    )(None)
    return [
        csym,
        pvts,
        (None if (rvt is None) else [rvt]),
        xa_append_fast(xa_be_wasm_gen_locals(), xa_be_wasm_state_locals()),
        a0
    ]

# Wasm valtypes of FFI parameters.
def xa_be_wasm_ffi_pvts(ps, acc):
    if (ps is None):
        return reverse(acc)
    else:
        return xa_be_wasm_ffi_pvts(tail(ps), cons(xa_be_wasm_ffi_vt(tail(head(ps))), acc))

# Wrap a host helper body under the activation protocol of export-c wrappers: recover a trapped previous activation,
# save the state into the six locals from sv, run the reversed fragment body (leaving a bt-typed value) inside try,
# yield the reversed fragment dflt on the exit tag, and restore the state on every exit.
def xa_be_wasm_helper_guard(sv, bt, body, dflt, mc):
    __th_1 = None
    __th_2 = xa_be_wasm_enter(mc, __th_1)
    __th_3 = xa_be_wasm_save_state(sv, __th_2)
    __th_4 = xa_obj_wasm_try(bt, __th_3)
    __th_5 = xa_be_wasm_acc_append(body, __th_4)
    __th_6 = xa_obj_wasm_catch(xa_be_wasm_exit_tag(), __th_5)
    __th_7 = xa_be_wasm_acc_append(dflt, __th_6)
    __th_8 = xa_obj_wasm_catch_all(__th_7)
    __th_9 = xa_be_wasm_restore_state(sv, mc, __th_8)
    __th_10 = xa_be_wasm_leave(__th_9)
    __th_11 = xa_obj_wasm_rethrow(0, __th_10)
    __th_12 = xa_obj_wasm_end(__th_11)
    __th_13 = xa_be_wasm_restore_state(sv, mc, __th_12)
    return xa_be_wasm_leave(__th_13)

# Generate the host helper exports (allocator, prefixed lifecycle, last error, output capture, exit code, and the
# alien_wasm_reset recovery call). The helpers that run wasm code follow the export-c activation protocol.
def xa_be_wasm_gen_helpers(mc, lib_pfx):
    scr = xa_be_wasm_scratch()
    init = xa_be_wasm_fidx("__wasm_rt_init", mc)
    pfx = (lib_pfx if stringp(lib_pfx) else "")
    return [
        [
            "alien_wasm_alloc",
            [127],
            [127],
            xa_be_wasm_state_locals(),
            xa_be_wasm_helper_guard(1, 127, (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    xa_obj_wasm_op(167, __th_5)
                                            )(xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_ffi_alloc", mc), __th_4))
                                    )(xa_obj_wasm_op(173, __th_3))
                            )(xa_obj_wasm_local_get(0, __th_2))
                    )(xa_obj_wasm_call(init, __th_1))
            )(None), xa_obj_wasm_i32_const(0, None), mc)
        ],
        [
            "alien_wasm_free",
            [127, 127],
            None,
            xa_be_wasm_state_locals(),
            xa_be_wasm_helper_guard(2, 64, (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (
                                                        lambda __th_6:
                                                            xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_ffi_free", mc), __th_6)
                                                    )(xa_obj_wasm_op(173, __th_5))
                                            )(xa_obj_wasm_local_get(1, __th_4))
                                    )(xa_obj_wasm_op(173, __th_3))
                            )(xa_obj_wasm_local_get(0, __th_2))
                    )(xa_obj_wasm_call(init, __th_1))
            )(None), None, mc)
        ],
        [
            "alien_wasm_reset",
            None,
            None,
            None,
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_reset_state", mc), __th_3)
                            )(xa_obj_wasm_global_set(xa_be_wasm_g_imp_rec(), __th_2))
                    )(xa_obj_wasm_i64_const(0, __th_1))
            )(None)
        ],
        [(pfx + "alien_abi_version"), None, [127], None, xa_obj_wasm_i32_const(1, None)],
        [
            (pfx + "alien_last_error"),
            None,
            [127],
            None,
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (
                                                        lambda __th_6:
                                                            (lambda __th_7: xa_obj_wasm_end(__th_7))(xa_obj_wasm_i32_const(0, __th_6))
                                                    )(xa_obj_wasm_else(__th_5))
                                            )(xa_obj_wasm_i32_const(xa_be_wasm_lasterr(), __th_4))
                                    )(xa_obj_wasm_if(127, __th_3))
                            )(xa_obj_wasm_mem(45, 0, 0, __th_2))
                    )(xa_obj_wasm_i32_const(xa_be_wasm_lasterr(), __th_1))
            )(None)
        ],
        [
            "alien_wasm_gc_stress",
            [127],
            None,
            None,
            xa_obj_wasm_global_set(xa_be_wasm_g_gc_stress(), xa_obj_wasm_local_get(0, None))
        ],
        [
            "alien_wasm_gc_stress_count",
            None,
            [126],
            None,
            xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress_count(), None)
        ],
        ["alien_out_ptr", None, [127], None, xa_obj_wasm_i32_const(xa_be_wasm_outbuf(), None)],
        ["alien_out_len", None, [127], None, xa_obj_wasm_mem(40, 2, 0, xa_obj_wasm_i32_const(scr, None))],
        [
            "alien_out_reset",
            None,
            None,
            None,
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (lambda __th_3: xa_obj_wasm_mem(54, 2, 0, __th_3))(xa_obj_wasm_i32_const(0, __th_2))
                    )(xa_obj_wasm_i32_const(scr, __th_1))
            )(None)
        ],
        [
            "alien_exit_code",
            None,
            [127],
            None,
            xa_obj_wasm_mem(40, 2, 0, xa_obj_wasm_i32_const((scr + 8), None))
        ],
        [
            (pfx + "alien_lib_init"),
            None,
            [127],
            xa_be_wasm_state_locals(),
            xa_be_wasm_helper_guard(0, 127, (
                lambda __th_1:
                    (lambda __th_2: xa_obj_wasm_i32_const(0, __th_2))(xa_obj_wasm_call(init, __th_1))
            )(None), xa_obj_wasm_i32_const(-1, None), mc)
        ],
        [(pfx + "alien_lib_thread_detach"), None, [127], None, xa_obj_wasm_i32_const(0, None)],
        [(pfx + "alien_lib_shutdown"), None, [127], None, xa_obj_wasm_i32_const(0, None)]
    ]

# Pass 1: assign addresses to every data label (quad 8, ascii len, zero-bytes n, align8/16).
def xa_be_wasm_data_pass1(ins, pos, amap):
    if (ins is None):
        return cons(pos, amap)
    else:
        x = head(ins)
        op = head(x)
        if al_num_eq(op, 0):
            return xa_be_wasm_data_pass1(tail(ins), pos, map_put(amap, nth(1, x), pos))
        elif (al_num_eq(op, 46) or al_num_eq(op, 47)):
            return xa_be_wasm_data_pass1(tail(ins), al_wrap((pos + 8)), amap)
        elif al_num_eq(op, 48):
            return xa_be_wasm_data_pass1(tail(ins), al_wrap((pos + al_len(nth(1, x)))), amap)
        elif al_num_eq(op, 49):
            return xa_be_wasm_data_pass1(tail(ins), al_wrap((pos + nth(1, x))), amap)
        elif al_num_eq(op, 50):
            return xa_be_wasm_data_pass1(tail(ins), xa_be_wasm_align(pos, 8), amap)
        elif al_num_eq(op, 51):
            return xa_be_wasm_data_pass1(tail(ins), xa_be_wasm_align(pos, 16), amap)
        else:
            raise RuntimeError(("xa-be-wasm: unsupported data IR op " + str(op)))

# Pass 2: emit data bytes (reversed) resolving quad-labels to addresses or closure-thunk table slots.
def xa_be_wasm_data_pass2(ins, pos, amap, mc, acc):
    if (ins is None):
        return cons(acc, mc)
    else:
        x = head(ins)
        op = head(x)
        if al_num_eq(op, 0):
            return xa_be_wasm_data_pass2(tail(ins), pos, amap, mc, acc)
        elif al_num_eq(op, 46):
            return xa_be_wasm_data_pass2(tail(ins), al_wrap((pos + 8)), amap, mc, xa_obj_wasm_le((nth(1, x) % 18446744073709551616), 8, acc))
        elif al_num_eq(op, 47):
            lbl = nth(1, x)
            fnm = xa_be_wasm_code_lbl_name(lbl, mc)
            if (not (fnm is None)):
                sr = xa_be_wasm_thunk_slot(fnm, mc)
                return xa_be_wasm_data_pass2(tail(ins), al_wrap((pos + 8)), amap, tail(sr), xa_obj_wasm_le(head(sr), 8, acc))
            else:
                a = amap.get(lbl)
                if (a is None):
                    raise RuntimeError(("xa-be-wasm: unresolved data label " + str(lbl)))
                else:
                    return xa_be_wasm_data_pass2(tail(ins), al_wrap((pos + 8)), amap, mc, xa_obj_wasm_le(a, 8, acc))
        elif al_num_eq(op, 48):
            return xa_be_wasm_data_pass2(tail(ins), al_wrap((pos + al_len(nth(1, x)))), amap, mc, xa_obj_wasm_str_bytes(nth(1, x), 0, al_len(nth(1, x)), acc))
        elif al_num_eq(op, 49):
            return xa_be_wasm_data_pass2(tail(ins), al_wrap((pos + nth(1, x))), amap, mc, xa_be_wasm_repeat(0, nth(1, x), acc))
        elif al_num_eq(op, 50):
            np = xa_be_wasm_align(pos, 8)
            return xa_be_wasm_data_pass2(tail(ins), np, amap, mc, xa_be_wasm_repeat(0, al_wrap((np - pos)), acc))
        elif al_num_eq(op, 51):
            np = xa_be_wasm_align(pos, 16)
            return xa_be_wasm_data_pass2(tail(ins), np, amap, mc, xa_be_wasm_repeat(0, al_wrap((np - pos)), acc))
        else:
            raise RuntimeError(("xa-be-wasm: unsupported data IR op " + str(op)))

# Split a forward byte list into (offset bytes) segments, skipping zero runs of 64+ bytes.
def xa_be_wasm_segments(bs, pos, cur, cur_start, zrun, acc):
    if (bs is None):
        return reverse((acc if (cur is None) else cons([cur_start, reverse(xa_be_wasm_drop_n(cur, zrun))], acc)))
    elif al_num_eq(head(bs), 0):
        if (cur is None):
            return xa_be_wasm_segments(tail(bs), al_wrap((pos + 1)), None, cur_start, 0, acc)
        elif (al_wrap((zrun + 1)) >= 64):
            return xa_be_wasm_segments(tail(bs), al_wrap((pos + 1)), None, 0, 0, cons([cur_start, reverse(xa_be_wasm_drop_n(cur, zrun))], acc))
        else:
            return xa_be_wasm_segments(tail(bs), al_wrap((pos + 1)), cons(0, cur), cur_start, al_wrap((zrun + 1)), acc)
    else:
        if (cur is None):
            return xa_be_wasm_segments(tail(bs), al_wrap((pos + 1)), [head(bs)], pos, 0, acc)
        else:
            return xa_be_wasm_segments(tail(bs), al_wrap((pos + 1)), cons(head(bs), cur), cur_start, 0, acc)

# Drop the first n elements of a list.
def xa_be_wasm_drop_n(xs, n):
    if ((n <= 0) or (xs is None)):
        return xs
    else:
        return xa_be_wasm_drop_n(tail(xs), al_wrap((n - 1)))

# Wasm-specific static cells appended to the data image (allocator heads, tail-call handoff buffer, and the messages of
# the frameless fatal-error stubs).
def xa_be_wasm_own_data():
    return [
        [50],
        [0, "rt_wasm_mm_free"],
        [46, 0],
        [0, "rt_wasm_mm_brk"],
        [46, 0],
        [0, "rt_wasm_ffi_extent"],
        [46, 0],
        [0, "rt_wasm_ffi_free_head"],
        [46, 0],
        [0, "rt_wasm_tail_argv"],
        [49, 8192],
        [0, "rt_wasm_msg_oob"],
        [48, xa_be_wasm_msg_oob()],
        [0, "rt_wasm_msg_stk"],
        [48, xa_be_wasm_msg_stk()],
        [50],
        [0, "rt_wasm_image_end"]
    ]

# Collect the label set defined by a normalized data IR list.
def xa_be_wasm_data_lbls(ins, m):
    if (ins is None):
        return m
    else:
        return xa_be_wasm_data_lbls(tail(ins), (map_put(m, nth(1, head(ins)), True) if al_num_eq(head(head(ins)), 0) else m))

# Register a list of AIR functions as callables with consecutive indices, returning (mc . next-idx).
def xa_be_wasm_reg_air(fns, idx, mc):
    if (fns is None):
        return cons(mc, idx)
    else:
        f = head(fns)
        rec = [
            idx,
            xa_be_wasm_ptypes(xa_air_fn_params(f), None),
            xa_air_fn_rets(f),
            al_bool((not (xa_air_v_has_attr_p(xa_air_fn_attrs(f), "var-results") is None)))
        ]
        return xa_be_wasm_reg_air(tail(fns), al_wrap((idx + 1)), map_put(mc, "fns", map_put(mc.get("fns"), xa_air_fn_name(f), rec)))

# AIR parameter type names of a parameter list.
def xa_be_wasm_ptypes(ps, acc):
    if (ps is None):
        return reverse(acc)
    else:
        return xa_be_wasm_ptypes(tail(ps), cons(xa_be_wasm_tyname(xa_air_v_param_type(head(ps))), acc))

# Register named callables with explicit records (name air-params air-rets) at consecutive indices.
def xa_be_wasm_reg_named(specs, idx, mc):
    if (specs is None):
        return cons(mc, idx)
    else:
        s = head(specs)
        return xa_be_wasm_reg_named(tail(specs), al_wrap((idx + 1)), map_put(mc, "fns", map_put(mc.get("fns"), nth(0, s), [idx, nth(1, s), nth(2, s), None])))

# Drop runtime functions that a wasm override replaces.
def xa_be_wasm_drop_overridden(fns, names, acc):
    if (fns is None):
        return reverse(acc)
    elif (not (names.get(xa_air_fn_name(head(fns))) is None)):
        return xa_be_wasm_drop_overridden(tail(fns), names, acc)
    else:
        return xa_be_wasm_drop_overridden(tail(fns), names, cons(head(fns), acc))

# Label -> AIR name map from a fn-lbl-map (flbl and clbl both resolve to the function).
def xa_be_wasm_lbl_map(flm, ks, m):
    if (ks is None):
        return m
    else:
        h = flm.get(head(ks))
        return xa_be_wasm_lbl_map(flm, tail(ks), (m if (h is None) else map_put(m, nth(0, h), head(ks))))

# Add identity label entries for a runtime label map (routine name -> label).
def xa_be_wasm_rt_lbl_map(rlm, ks, m):
    if (ks is None):
        return m
    else:
        l = rlm.get(head(ks))
        return xa_be_wasm_rt_lbl_map(rlm, tail(ks), (map_put(m, l, head(ks)) if stringp(l) else m))

# Extern-c imports: (list import-entries imports-map) with entries (module field pvts rvts).
def xa_be_wasm_ext_imports(exts, idx, ents, m):
    if (exts is None):
        return [reverse(ents), m, idx]
    else:
        d = head(exts)
        sym_2 = xa_ffi_ext_c_sym(d)
        pvts = xa_be_wasm_ffi_pvts(xa_ffi_ext_params(d), None)
        rt = xa_ffi_ext_ret(d)
        rvt = (None if al_equal(str(rt), "void") else xa_be_wasm_ffi_vt(rt))
        signed = (al_equal(str(rt), "i32") or al_equal(str(rt), "int"))
        if (not (m.get(sym_2) is None)):
            return xa_be_wasm_ext_imports(tail(exts), idx, ents, m)
        else:
            return xa_be_wasm_ext_imports(tail(exts), al_wrap((idx + 1)), cons(["env", sym_2, pvts, (None if (rvt is None) else [rvt])], ents), map_put(m, sym_2, [idx, pvts, rvt, signed]))

# Intern a function type (params . results) returning (typeidx . mc).
def xa_be_wasm_type_idx(pv, rv, mc):
    key = format_sexp(cons(pv, rv))
    hit = mc.get("types").get(key)
    if (not (hit is None)):
        return cons(hit, mc)
    else:
        k = mc.get("ntypes")
        return cons(
            k,
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    xa_be_wasm_mput("typelist", cons([pv, rv], mc.get("typelist")), __th_3)
                            )(xa_be_wasm_mput("ntypes", al_wrap((k + 1)), __th_2))
                    )(xa_be_wasm_mput("types", map_put(mc.get("types"), key, k), __th_1))
            )(mc)
        )

# Turn compiled records (name pv rv locals body-rev) into encoder funcs with resolved bodies and type indices.
def xa_be_wasm_finish_funcs(recs, amap, mc, acc, names):
    if (recs is None):
        return [reverse(acc), mc, reverse(names)]
    else:
        r = head(recs)
        tr = xa_be_wasm_type_idx(nth(1, r), nth(2, r), mc)
        body = xa_be_wasm_resolve_body(nth(4, r), amap, None)
        return xa_be_wasm_finish_funcs(tail(recs), amap, tail(tr), cons([head(tr), nth(3, r), body], acc), cons(nth(0, r), names))

# Build thunk records for every allocated closure slot (slot order 1..n).
def xa_be_wasm_thunk_recs(ord, mc, acc):
    if (ord is None):
        return acc
    else:
        nm = head(ord)
        locals = (xa_be_wasm_gen_locals() if al_truthy(xa_be_wasm_variadic_p(nm, mc)) else None)
        return xa_be_wasm_thunk_recs(tail(ord), mc, cons([("__thunk_" + nm), [126, 127, 127], [126], locals, xa_be_wasm_thunk_body(nm, mc)], acc))

# Stub records from stub specs.
def xa_be_wasm_stub_recs(specs, mc, acc):
    if (specs is None):
        return reverse(acc)
    else:
        s = head(specs)
        b = xa_be_wasm_stub_body(nth(0, s), mc)
        return xa_be_wasm_stub_recs(tail(specs), mc, cons([nth(0, s), nth(3, s), nth(4, s), nth(0, b), nth(1, b)], acc))

# Export entries for generated helper and entry records.
def xa_be_wasm_exports_for(names, idx, acc):
    if (names is None):
        return reverse(acc)
    else:
        return xa_be_wasm_exports_for(tail(names), al_wrap((idx + 1)), cons([head(names), 0, idx], acc))

# Record names of a record list.
def xa_be_wasm_rec_names(recs, acc):
    if (recs is None):
        return reverse(acc)
    else:
        return xa_be_wasm_rec_names(tail(recs), cons(nth(0, head(recs)), acc))

# Entry function choice (xa-cli-main, else main) among compiled user functions.
def xa_be_wasm_entry_name(mc):
    if (not (xa_be_wasm_fn_info("xa-cli-main", mc) is None)):
        return "xa-cli-main"
    elif (not (xa_be_wasm_fn_info("main", mc) is None)):
        return "main"
    else:
        return None

# Specs (name air-params air-rets) of the generated functions in emission order.
def xa_be_wasm_gen_specs(lib_p, exps):
    base = [["xa_init_program", None, None], ["__wasm_rt_init", None, None]]
    especs = xa_be_wasm_exp_specs(exps, None)
    return xa_append_fast(base, (especs if al_truthy(lib_p) else cons(["__wasm_main", None, None], especs)))

# Specs of export-c wrappers.
def xa_be_wasm_exp_specs(exps, acc):
    if (exps is None):
        return reverse(acc)
    else:
        return xa_be_wasm_exp_specs(tail(exps), cons([("__wasm_exp_" + xa_ffi_exp_c_sym(head(exps))), None, None], acc))

# Generate export-c wrapper records.
def xa_be_wasm_gen_exports(exps, mc, acc):
    if (exps is None):
        return reverse(acc)
    else:
        return xa_be_wasm_gen_exports(tail(exps), mc, cons(xa_be_wasm_gen_export(head(exps), mc), acc))

# Runtime `.data` forms of a wasm32 module: the portable M4b runtime data plus the PAL-only globals (perm slab head,
# library lifecycle state) that relocatable builds keep out of the static zero-libc table.
def xa_be_wasm_rt_data(bclo_refs):
    return xa_append_fast(xa_air_m4b_rt_data_opts(bclo_refs, None), xa_air_m4b_rt_data_pal())

# Compile a verified AIR-L module (plus the shaken portable runtime) to a binary .wasm module byte list.
def xa_be_wasm_compile_mod(cmod, lmod, top_fn, fn_lbl_map, data_map, lib_p, lib_pfx, exps, exts, tgt_desc, nursery_bytes):
    check = xa_air_verify_mod_opts(lmod, True)
    _ = (True if al_truthy(head(check)) else raise_err(xa_air_drv_join_errs(nth(1, check), "")))
    td = tgt_desc
    wasi = xa_tgt_wasi_p(td)
    has_ffi = (al_bool((not (exps is None))) or al_bool((not (exts is None))))
    bclo_tbl = xa_air_rt_bclo_table()
    bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod)
    bclo_flbls = xa_be_a64_collect_bclo_flbls(bclo_refs0, bclo_tbl, None)
    extra_roots = xa_append_fast(
        xa_obj_rt_extra_roots(None, has_ffi, bclo_flbls),
        [
            "rt_init_main_tc",
            "rt_intern_buf",
            "rt_cstr_to_num",
            "rt_b_cons",
            "rt_b_vec",
            "rt_b_map_from_pairs",
            "rt_err_arity_clo",
            "rt_err_notfn",
            "rt_err_not_vec",
            "rt_fatal_str",
            "rt_alloc_clo",
            "rt_rem_slot",
            "rt_arena_enter",
            "rt_arena_exit",
            "rt_arena_exit_mv",
            "rt_arena_unwind_to_depth",
            "rt_ffi_cleanup_unwind",
            "rt_div_zero",
            "rt_err_type",
            "rt_b_error",
            "rt_sb_stack_err",
            "rt_gc_run",
            "rt_w1s_io_err",
            "rt_w1s_chk_cap",
            "rt_u64_to_val",
            "rt_ffi_i64_to_val",
            "rt_ffi_u64_to_val",
            "rt_ffi_val_to_i64",
            "rt_ffi_val_to_u64",
            "rt_ffi_val_to_i32",
            "rt_ffi_val_to_u32",
            "rt_ffi_box_f64",
            "rt_ffi_val_to_f64",
            "rt_ffi_val_to_f32",
            "rt_ffi_val_to_bool",
            "rt_ffi_bool_to_val",
            "rt_ffi_cstr_to_val"
        ]
    )
    rt_pr = xa_air_rt_shaken_mod_and_lbl_map_opts(td, lmod, extra_roots, None)
    rt_mod = head(rt_pr)
    rt_lbl_map = tail(rt_pr)
    bclo_refs1 = xa_air_m4b_merge_bclos(bclo_refs0, xa_air_rt_collect_bclo_refs(rt_mod, cmod))
    rt_mod_data = xa_air_mod_data(rt_mod)
    rt_dm = xa_air_build_data_map_loop(rt_mod_data, {})
    cmod1 = xa_air_preintern_data_loop(rt_mod_data, cmod)
    own_fns = xa_be_wasm_lower_own(td)
    ovr = xa_be_wasm_override_names()
    ufns = xa_air_mod_funcs(lmod)
    rfns = xa_be_wasm_drop_overridden(xa_air_mod_funcs(rt_mod), ovr, None)
    wasi_imps = (
        [
            ["wasi_snapshot_preview1", "fd_write", [127, 127, 127, 127], [127]],
            ["wasi_snapshot_preview1", "fd_read", [127, 127, 127, 127], [127]],
            ["wasi_snapshot_preview1", "clock_time_get", [127, 126, 127], [127]],
            ["wasi_snapshot_preview1", "proc_exit", [127], None]
        ]
        if al_truthy(wasi)
        else None
    )
    nwi = xa_list_len(wasi_imps)
    ei = xa_be_wasm_ext_imports(exts, nwi, None, {})
    imports = xa_append_fast(wasi_imps, nth(0, ei))
    nimp = nth(2, ei)
    mc0 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            (
                                                                                                lambda __th_12:
                                                                                                    (
                                                                                                        lambda __th_13:
                                                                                                            xa_be_wasm_mput("nursery", (nursery_bytes if numberp(nursery_bytes) else 4194304), __th_13)
                                                                                                    )(xa_be_wasm_mput("flm-any", fn_lbl_map, __th_12))
                                                                                            )(xa_be_wasm_mput("typelist", [[None, None], [[126, 127, 127], [126]]], __th_11))
                                                                                    )(xa_be_wasm_mput("ntypes", 2, __th_10))
                                                                            )(xa_be_wasm_mput("types", map_put(map_put({}, format_sexp(cons([126, 127, 127], [126])), 0), format_sexp(cons(None, None)), 1), __th_9))
                                                                    )(xa_be_wasm_mput("imports", nth(1, ei), __th_8))
                                                            )(xa_be_wasm_mput("lib-p", lib_p, __th_7))
                                                    )(xa_be_wasm_mput("wasi", wasi, __th_6))
                                            )(xa_be_wasm_mput("nthunk", 0, __th_5))
                                    )(xa_be_wasm_mput("thunk-ord", None, __th_4))
                            )(xa_be_wasm_mput("thunks", {}, __th_3))
                    )(xa_be_wasm_mput("fns", {}, __th_2))
            )(xa_be_wasm_mput("cmod", cmod1, __th_1))
    )({})
    mc0b = (
        head(xa_be_wasm_reg_named([
            ["wasi_fd_write", None, None],
            ["wasi_fd_read", None, None],
            ["wasi_clock_time_get", None, None],
            ["wasi_proc_exit", None, None]
        ], 0, mc0))
        if al_truthy(wasi)
        else mc0
    )
    r1 = xa_be_wasm_reg_air(ufns, nimp, mc0b)
    r2 = xa_be_wasm_reg_air(rfns, tail(r1), head(r1))
    r3 = xa_be_wasm_reg_air(own_fns, tail(r2), head(r2))
    stub_specs = xa_be_wasm_stub_specs()
    r4 = xa_be_wasm_reg_named(stub_specs, tail(r3), head(r3))
    gspecs = xa_be_wasm_gen_specs(lib_p, exps)
    r5 = xa_be_wasm_reg_named(gspecs, tail(r4), head(r4))
    helpers_n = 14
    gen_base = tail(r4)
    thunk_base = al_wrap((tail(r5) + helpers_n))
    lbl2 = xa_be_wasm_rt_lbl_map(rt_lbl_map, map_keys(rt_lbl_map), xa_be_wasm_lbl_map(fn_lbl_map, map_keys(fn_lbl_map), map_put({}, "xa_init_program", "xa_init_program")))
    rtdata0 = xa_norm_insts(xa_be_wasm_rt_data(bclo_refs1))
    dlbls = xa_be_wasm_data_lbls(xa_norm_insts(xa_build_user_data(cmod1)), xa_be_wasm_data_lbls(rtdata0, xa_be_wasm_data_lbls(xa_be_wasm_own_data(), {})))
    dlbls2 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    xa_be_wasm_mput("rt_wasm_ffi_limit", True, __th_4)
                            )(xa_be_wasm_mput("rt_wasm_ffi_base", True, __th_3))
                    )(xa_be_wasm_mput("rt_wasm_mmap_base", True, __th_2))
            )(xa_be_wasm_mput("rt_wasm_scratch_cells", True, __th_1))
    )(dlbls)
    mc1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_wasm_mput("data-lbls", dlbls2, __th_2)
            )(xa_be_wasm_mput("lbl2name", lbl2, __th_1))
    )(head(r5))
    cu = xa_be_wasm_compile_fns(ufns, data_map, fn_lbl_map, None, mc1, None)
    cr = xa_be_wasm_compile_fns(rfns, rt_dm, rt_lbl_map, True, tail(cu), None)
    co = xa_be_wasm_compile_fns(own_fns, rt_dm, rt_lbl_map, True, tail(cr), None)
    mc2 = tail(co)
    stubs = xa_be_wasm_stub_recs(stub_specs, mc2, None)
    gi = xa_be_wasm_gen_init_program(top_fn, mc2)
    mc3 = tail(gi)
    rti = xa_be_wasm_gen_rt_init(mc3)
    exp_recs = xa_be_wasm_gen_exports(exps, mc3, None)
    gens = (
        exp_recs
        if al_truthy(lib_p)
        else cons(xa_be_wasm_gen_main(xa_be_wasm_entry_name(mc3), mc3), exp_recs)
    )
    helpers = xa_be_wasm_gen_helpers(mc3, lib_pfx)
    _hn = (
        True
        if al_num_eq(xa_list_len(helpers), helpers_n)
        else raise_err(("xa-be-wasm: " + (str(xa_list_len(helpers)) + " host helper exports, but helpers-n reserves " + str(helpers_n))))
    )
    cm3 = mc3.get("cmod")
    udata = xa_norm_insts(xa_build_user_data(cm3))
    rtdata = xa_norm_insts(xa_be_wasm_rt_data(bclo_refs1))
    data_all = xa_append_fast(rtdata, xa_append_fast(udata, xa_be_wasm_own_data()))
    base = xa_be_wasm_data_base()
    p1 = xa_be_wasm_data_pass1(data_all, base, {})
    data_end = head(p1)
    ffi_base = xa_be_wasm_align(data_end, 65536)
    ffi_limit = (ffi_base + xa_be_wasm_ffi_size())
    mmap_base = ffi_limit
    amap = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    xa_be_wasm_mput("rt_wasm_ffi_limit", ffi_limit, __th_4)
                            )(xa_be_wasm_mput("rt_wasm_ffi_base", ffi_base, __th_3))
                    )(xa_be_wasm_mput("rt_wasm_mmap_base", mmap_base, __th_2))
            )(xa_be_wasm_mput("rt_wasm_scratch_cells", xa_be_wasm_scratch(), __th_1))
    )(tail(p1))
    p2 = xa_be_wasm_data_pass2(data_all, base, amap, mc3, None)
    mc4 = tail(p2)
    segs = xa_be_wasm_segments(reverse(head(p2)), base, None, 0, 0, None)
    thunks = xa_be_wasm_thunk_recs(mc4.get("thunk-ord"), mc4, None)
    all_recs = xa_append_fast(
        reverse(head(cu)),
        xa_append_fast(
            reverse(head(cr)),
            xa_append_fast(
                reverse(head(co)),
                xa_append_fast(
                    stubs,
                    xa_append_fast([head(gi), rti], xa_append_fast(gens, xa_append_fast(helpers, thunks)))
                )
            )
        )
    )
    fin = xa_be_wasm_finish_funcs(all_recs, amap, mc4, None, None)
    mc5 = nth(1, fin)
    imp_r = xa_be_wasm_import_types(imports, mc5, None)
    mc6 = tail(imp_r)
    image_pages = al_div(mmap_base, 65536)
    init_pages = (image_pages if (image_pages > 128) else 128)
    nthunk = mc6.get("nthunk")
    gen_names = xa_be_wasm_rec_names(xa_append_fast(gens, helpers), None)
    exports = cons(["memory", 2, 0], xa_be_wasm_exports_for(gen_names, al_wrap((gen_base + 2)), None))
    spec = [
        cons(sym("types"), reverse(mc6.get("typelist"))),
        cons(sym("imports"), head(imp_r)),
        cons(sym("funcs"), nth(0, fin)),
        cons(sym("table"), [al_wrap((nthunk + 1)), al_wrap((nthunk + 1))]),
        cons(sym("memory"), [init_pages, xa_be_wasm_max_pages()]),
        cons(sym("tags"), [xa_be_wasm_void_type(), xa_be_wasm_void_type()]),
        cons(sym("globals"), xa_be_wasm_globals(((init_pages * 65536) - 4096), ffi_base, ffi_limit)),
        cons(sym("exports"), exports),
        cons(sym("start"), None),
        cons(
            sym("elems"),
            (None if al_num_eq(nthunk, 0) else [[1, xa_be_wasm_iota_from(thunk_base, nthunk, None)]])
        ),
        cons(sym("datas"), segs),
        cons(sym("names"), xa_append_fast(xa_be_wasm_import_names(imports, None), nth(2, fin)))
    ]
    if (init_pages >= xa_be_wasm_max_pages()):
        raise RuntimeError("xa-be-wasm: static image exceeds the 256 MiB wasm32 memory ceiling")
    else:
        return xa_obj_wasm_emit(spec)

# Encoder import entries with interned type indices.
def xa_be_wasm_import_types(imps, mc, acc):
    if (imps is None):
        return cons(reverse(acc), mc)
    else:
        i = head(imps)
        tr = xa_be_wasm_type_idx(nth(2, i), nth(3, i), mc)
        return xa_be_wasm_import_types(tail(imps), tail(tr), cons([nth(0, i), nth(1, i), head(tr)], acc))

# Debug names for imported functions.
def xa_be_wasm_import_names(imps, acc):
    if (imps is None):
        return reverse(acc)
    else:
        return xa_be_wasm_import_names(tail(imps), cons(("import:" + nth(1, head(imps))), acc))

# List base, base+1, ..., base+n-1.
def xa_be_wasm_iota_from(base, n, acc):
    if (n <= 0):
        return reverse(acc)
    else:
        return xa_be_wasm_iota_from(al_wrap((base + 1)), al_wrap((n - 1)), cons(base, acc))

# Global declarations (indices match xa-be-wasm-g-*).
def xa_be_wasm_globals(memlim, ffi_base, ffi_limit):
    z64 = reverse(xa_obj_wasm_i64_const(0, None))
    z32 = reverse(xa_obj_wasm_i32_const(0, None))
    return [
        [126, True, z64],
        [126, True, z64],
        [126, True, z64],
        [126, True, reverse(xa_obj_wasm_i64_const(xa_be_wasm_shadow_hi(), None))],
        [126, True, z64],
        [127, True, z32],
        [126, True, z64],
        [126, True, z64],
        [126, True, z64],
        [126, True, z64],
        [126, True, z64],
        [126, True, z64],
        [126, True, z64],
        [126, True, reverse(xa_obj_wasm_i64_const(memlim, None))],
        [127, True, z32],
        [126, True, reverse(xa_obj_wasm_i64_const(ffi_base, None))],
        [126, True, reverse(xa_obj_wasm_i64_const(ffi_limit, None))],
        [127, True, z32],
        [126, True, z64],
        [127, True, z32],
        [126, True, z64]
    ]

