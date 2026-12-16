# [Alien pure view (python) | 77 fns, 0 structs | 0 effectful]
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
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Encode a 3-register ARMv8 instruction word `(base | rm<<16 | rn<<5 | rd)` as `(raw-u32 w)`.
def xa_r4a_r3(base, rd, rn, rm):
    return [sym("raw-u32"), (base | (al_wrap((rm << 16)) | (al_wrap((rn << 5)) | rd)))]

# Encode a 2-register ARMv8 instruction word `(base | rn<<5 | rd)` as `(raw-u32 w)`.
def xa_r4a_r2(base, rd, rn):
    return [sym("raw-u32"), (base | (al_wrap((rn << 5)) | rd))]

# Emit one NEON 16B/iter byte-op loop onto reversed accumulator `acc` (x1=dst, x2=a, x3=b, x4=cnt16).
# local
def xa_r4a_byte_op_arm(acc, lhead, ins, ldone):
    __th_1 = acc
    __th_2 = cons([sym("lbl"), lhead], __th_1)
    __th_3 = cons(xa_r4a_r2(1019282432, 0, 2), __th_2)
    __th_4 = cons(xa_r4a_r2(1019282432, 1, 3), __th_3)
    __th_5 = cons(ins, __th_4)
    __th_6 = cons(xa_r4a_r2(1015088128, 0, 1), __th_5)
    __th_7 = cons([sym("sub-i"), 4, 4, 16], __th_6)
    __th_8 = cons([sym("cbnz"), 4, lhead], __th_7)
    return cons([sym("b"), ldone], __th_8)

# Emit `rt_r4_byte_op_hw(x0=op, x1=dst, x2=a, x3=b, x4=cnt16, x5=mode) -> x0=0`.
# local
def xa_r4a_byte_op_ir(lbl):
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
                                                                                            cons([sym("b"), ".Lr4b_5"], __th_11)
                                                                                    )(cons([sym("bcond"), "eq", ".Lr4b_4"], __th_10))
                                                                            )(cons([sym("cmp-i"), 0, 4], __th_9))
                                                                    )(cons([sym("bcond"), "eq", ".Lr4b_3"], __th_8))
                                                            )(cons([sym("cmp-i"), 0, 3], __th_7))
                                                    )(cons([sym("bcond"), "eq", ".Lr4b_2"], __th_6))
                                            )(cons([sym("cmp-i"), 0, 2], __th_5))
                                    )(cons([sym("bcond"), "eq", ".Lr4b_1"], __th_4))
                            )(cons([sym("cmp-i"), 0, 1], __th_3))
                    )(cons([sym("bcond"), "eq", ".Lr4b_0"], __th_2))
            )(cons([sym("cmp-i"), 0, 0], __th_1))
    )([[sym("lbl"), lbl]])
    a1 = xa_r4a_byte_op_arm(a0, ".Lr4b_0", [sym("v-add"), sym("b16"), 0, 0, 1], ".Lr4b_done")
    a2 = xa_r4a_byte_op_arm(a1, ".Lr4b_1", [sym("v-sub"), sym("b16"), 0, 0, 1], ".Lr4b_done")
    a3 = xa_r4a_byte_op_arm(a2, ".Lr4b_2", xa_r4a_r3(1847591936, 0, 0, 1), ".Lr4b_done")
    a4 = xa_r4a_byte_op_arm(a3, ".Lr4b_3", xa_r4a_r3(1847620608, 0, 0, 1), ".Lr4b_done")
    a5 = xa_r4a_byte_op_arm(a4, ".Lr4b_4", xa_r4a_r3(1847618560, 0, 0, 1), ".Lr4b_done")
    a6 = xa_r4a_byte_op_arm(a5, ".Lr4b_5", xa_r4a_r3(1847616512, 0, 0, 1), ".Lr4b_done")
    return reverse(
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (lambda __th_4: cons([sym("ret")], __th_4))(cons([sym("str-x"), 31, 28, 224], __th_3))
                        )(cons([sym("movz"), 0, 0, 0], __th_2))
                )(cons([sym("lbl"), ".Lr4b_done"], __th_1))
        )(a6)
    )

# Emit `rt_r4_swizzle4_hw(x0=dst, x1=src, x2=perm, x3=cnt_px4, x4=mode) -> x0=0`.
# Builds 16B TBL index mask (`[sp..sp+15]`) and OR-0xff mask (`[sp+16..sp+31]`), then runs NEON 4 px/iter.
# local
def xa_r4a_swizzle4_ir(lbl):
    return reverse((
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
                                                                                                                                                                                                                                                                                                                                                                    (lambda __th_45: cons([sym("ret")], __th_45))(cons([sym("str-x"), 31, 28, 224], __th_44))
                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("movz"), 0, 0, 0], __th_43))
                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("add-i"), 31, 31, 32], __th_42))
                                                                                                                                                                                                                                                                                                                                            )(cons([sym("cbnz"), 3, ".Lr4sw_lp"], __th_41))
                                                                                                                                                                                                                                                                                                                                    )(cons([sym("sub-i"), 3, 3, 4], __th_40))
                                                                                                                                                                                                                                                                                                                            )(cons(xa_r4a_r2(1015088128, 0, 0), __th_39))
                                                                                                                                                                                                                                                                                                                    )(cons([sym("v-orr"), sym("b16"), 0, 0, 2], __th_38))
                                                                                                                                                                                                                                                                                                            )(cons(xa_r4a_r3(1308622848, 0, 0, 1), __th_37))
                                                                                                                                                                                                                                                                                                    )(cons(xa_r4a_r2(1019282432, 0, 1), __th_36))
                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr4sw_lp"], __th_35))
                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-q"), 2, 31, 16], __th_34))
                                                                                                                                                                                                                                                                            )(cons([sym("ldr-q"), 1, 31, 0], __th_33))
                                                                                                                                                                                                                                                                    )(cons([sym("bcond"), "lo", ".Lr4sw_m"], __th_32))
                                                                                                                                                                                                                                                            )(cons([sym("cmp-i"), 5, 16], __th_31))
                                                                                                                                                                                                                                                    )(cons([sym("add-i"), 5, 5, 1], __th_30))
                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr4sw_n"], __th_29))
                                                                                                                                                                                                                                    )(cons([sym("str-b"), 11, 10, 16], __th_28))
                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr4sw_ff"], __th_27))
                                                                                                                                                                                                                    )(cons([sym("b"), ".Lr4sw_n"], __th_26))
                                                                                                                                                                                                            )(cons([sym("str-b"), 31, 10, 16], __th_25))
                                                                                                                                                                                                    )(cons([sym("bcond"), "eq", ".Lr4sw_ff"], __th_24))
                                                                                                                                                                                            )(cons([sym("cmp-i"), 8, 5], __th_23))
                                                                                                                                                                                    )(cons([sym("str-b"), 11, 10, 0], __th_22))
                                                                                                                                                                            )(cons([sym("add-r"), 10, 17, 5], __th_21))
                                                                                                                                                                    )(cons([sym("movz"), 11, 255, 0], __th_20))
                                                                                                                                                            )(cons([sym("lbl"), ".Lr4sw_c"], __th_19))
                                                                                                                                                    )(cons([sym("b"), ".Lr4sw_n"], __th_18))
                                                                                                                                            )(cons([sym("str-b"), 31, 10, 16], __th_17))
                                                                                                                                    )(cons([sym("str-b"), 8, 10, 0], __th_16))
                                                                                                                            )(cons([sym("add-r"), 10, 17, 5], __th_15))
                                                                                                                    )(cons([sym("add-r"), 8, 8, 9], __th_14))
                                                                                                            )(cons([sym("bcond"), "ge", ".Lr4sw_c"], __th_13))
                                                                                                    )(cons([sym("cmp-i"), 8, 4], __th_12))
                                                                                            )(cons([sym("ubfm"), 9, 9, 62, 61], __th_11))
                                                                                    )(cons([sym("ubfm"), 9, 5, 2, 63], __th_10))
                                                                            )(cons([sym("ubfm"), 8, 8, 0, 2], __th_9))
                                                                    )(cons([sym("lsrv"), 8, 2, 7], __th_8))
                                                            )(cons([sym("add-r"), 7, 7, 6], __th_7))
                                                    )(cons([sym("add-r"), 7, 6, 6], __th_6))
                                            )(cons([sym("ubfm"), 6, 5, 0, 1], __th_5))
                                    )(cons([sym("lbl"), ".Lr4sw_m"], __th_4))
                            )(cons([sym("movz"), 5, 0, 0], __th_3))
                    )(cons([sym("add-i"), 17, 31, 0], __th_2))
            )(cons([sym("sub-i"), 31, 31, 32], __th_1))
    )([[sym("lbl"), lbl]]))

# Emit `rt_r4_deinterleave_hw(x0=dst, x1=dstr, x2=src, x3=ch, x4=cnt16, x5=mode) -> x0=0`.
# Native ARMv8 NEON `ld2`/`ld3`/`ld4` 16 pixels/iter.
# local
def xa_r4a_deinterleave_ir(lbl):
    return reverse((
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
                                                                                                                                                                                                                                                                            (lambda __th_34: cons([sym("ret")], __th_34))(cons([sym("str-x"), 31, 28, 224], __th_33))
                                                                                                                                                                                                                                                                    )(cons([sym("movz"), 0, 0, 0], __th_32))
                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr4d_ok"], __th_31))
                                                                                                                                                                                                                                                    )(cons([sym("cbnz"), 4, ".Lr4d_3"], __th_30))
                                                                                                                                                                                                                                            )(cons([sym("sub-i"), 4, 4, 16], __th_29))
                                                                                                                                                                                                                                    )(cons(xa_r4a_r2(1015088128, 2, 7), __th_28))
                                                                                                                                                                                                                            )(cons(xa_r4a_r2(1015088128, 1, 6), __th_27))
                                                                                                                                                                                                                    )(cons(xa_r4a_r2(1015088128, 0, 0), __th_26))
                                                                                                                                                                                                            )(cons(xa_r4a_r2(1289699328, 0, 2), __th_25))
                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr4d_3"], __th_24))
                                                                                                                                                                                            )(cons([sym("b"), ".Lr4d_ok"], __th_23))
                                                                                                                                                                                    )(cons([sym("cbnz"), 4, ".Lr4d_2"], __th_22))
                                                                                                                                                                            )(cons([sym("sub-i"), 4, 4, 16], __th_21))
                                                                                                                                                                    )(cons(xa_r4a_r2(1015088128, 1, 6), __th_20))
                                                                                                                                                            )(cons(xa_r4a_r2(1015088128, 0, 0), __th_19))
                                                                                                                                                    )(cons(xa_r4a_r2(1289715712, 0, 2), __th_18))
                                                                                                                                            )(cons([sym("lbl"), ".Lr4d_2"], __th_17))
                                                                                                                                    )(cons([sym("b"), ".Lr4d_ok"], __th_16))
                                                                                                                            )(cons([sym("cbnz"), 4, ".Lr4d_4"], __th_15))
                                                                                                                    )(cons([sym("sub-i"), 4, 4, 16], __th_14))
                                                                                                            )(cons(xa_r4a_r2(1015088128, 3, 8), __th_13))
                                                                                                    )(cons(xa_r4a_r2(1015088128, 2, 7), __th_12))
                                                                                            )(cons(xa_r4a_r2(1015088128, 1, 6), __th_11))
                                                                                    )(cons(xa_r4a_r2(1015088128, 0, 0), __th_10))
                                                                            )(cons(xa_r4a_r2(1289682944, 0, 2), __th_9))
                                                                    )(cons([sym("lbl"), ".Lr4d_4"], __th_8))
                                                            )(cons([sym("bcond"), "eq", ".Lr4d_3"], __th_7))
                                                    )(cons([sym("cmp-i"), 3, 3], __th_6))
                                            )(cons([sym("bcond"), "eq", ".Lr4d_2"], __th_5))
                                    )(cons([sym("cmp-i"), 3, 2], __th_4))
                            )(cons([sym("add-r"), 8, 7, 1], __th_3))
                    )(cons([sym("add-r"), 7, 6, 1], __th_2))
            )(cons([sym("add-r"), 6, 0, 1], __th_1))
    )([[sym("lbl"), lbl]]))

# Emit `rt_r4_interleave_hw(x0=dst, x1=src, x2=sstr, x3=ch, x4=cnt16, x5=mode) -> x0=0`.
# Native ARMv8 NEON `st2`/`st3`/`st4` 16 pixels/iter.
# local
def xa_r4a_interleave_ir(lbl):
    return reverse((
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
                                                                                                                                                                                                                                                                            (lambda __th_34: cons([sym("ret")], __th_34))(cons([sym("str-x"), 31, 28, 224], __th_33))
                                                                                                                                                                                                                                                                    )(cons([sym("movz"), 0, 0, 0], __th_32))
                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr4i_ok"], __th_31))
                                                                                                                                                                                                                                                    )(cons([sym("cbnz"), 4, ".Lr4i_3"], __th_30))
                                                                                                                                                                                                                                            )(cons([sym("sub-i"), 4, 4, 16], __th_29))
                                                                                                                                                                                                                                    )(cons(xa_r4a_r2(1285505024, 0, 0), __th_28))
                                                                                                                                                                                                                            )(cons(xa_r4a_r2(1019282432, 2, 7), __th_27))
                                                                                                                                                                                                                    )(cons(xa_r4a_r2(1019282432, 1, 6), __th_26))
                                                                                                                                                                                                            )(cons(xa_r4a_r2(1019282432, 0, 1), __th_25))
                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr4i_3"], __th_24))
                                                                                                                                                                                            )(cons([sym("b"), ".Lr4i_ok"], __th_23))
                                                                                                                                                                                    )(cons([sym("cbnz"), 4, ".Lr4i_2"], __th_22))
                                                                                                                                                                            )(cons([sym("sub-i"), 4, 4, 16], __th_21))
                                                                                                                                                                    )(cons(xa_r4a_r2(1285521408, 0, 0), __th_20))
                                                                                                                                                            )(cons(xa_r4a_r2(1019282432, 1, 6), __th_19))
                                                                                                                                                    )(cons(xa_r4a_r2(1019282432, 0, 1), __th_18))
                                                                                                                                            )(cons([sym("lbl"), ".Lr4i_2"], __th_17))
                                                                                                                                    )(cons([sym("b"), ".Lr4i_ok"], __th_16))
                                                                                                                            )(cons([sym("cbnz"), 4, ".Lr4i_4"], __th_15))
                                                                                                                    )(cons([sym("sub-i"), 4, 4, 16], __th_14))
                                                                                                            )(cons(xa_r4a_r2(1285488640, 0, 0), __th_13))
                                                                                                    )(cons(xa_r4a_r2(1019282432, 3, 8), __th_12))
                                                                                            )(cons(xa_r4a_r2(1019282432, 2, 7), __th_11))
                                                                                    )(cons(xa_r4a_r2(1019282432, 1, 6), __th_10))
                                                                            )(cons(xa_r4a_r2(1019282432, 0, 1), __th_9))
                                                                    )(cons([sym("lbl"), ".Lr4i_4"], __th_8))
                                                            )(cons([sym("bcond"), "eq", ".Lr4i_3"], __th_7))
                                                    )(cons([sym("cmp-i"), 3, 3], __th_6))
                                            )(cons([sym("bcond"), "eq", ".Lr4i_2"], __th_5))
                                    )(cons([sym("cmp-i"), 3, 2], __th_4))
                            )(cons([sym("add-r"), 8, 7, 2], __th_3))
                    )(cons([sym("add-r"), 7, 6, 2], __th_2))
            )(cons([sym("add-r"), 6, 1, 2], __th_1))
    )([[sym("lbl"), lbl]]))

# Emit NEON lane-loader for `rt_r4_macc_u8_hw`: loads 16 u8s from `[x9]` with stride `x10` into `v16`.
# local
def xa_r4a_macc_load(acc):
    __th_1 = acc
    __th_2 = cons([sym("cmp-i"), 10, 1], __th_1)
    __th_3 = cons([sym("bcond"), "eq", ".Lr4m_s1"], __th_2)
    __th_4 = cons([sym("add-i"), 11, 10, 4], __th_3)
    __th_5 = cons([sym("cbz"), 11, ".Lr4m_sm4"], __th_4)
    __th_6 = cons([sym("add-i"), 11, 10, 2], __th_5)
    __th_7 = cons([sym("cbz"), 11, ".Lr4m_sm2"], __th_6)
    __th_8 = cons([sym("cmp-i"), 10, 0], __th_7)
    __th_9 = cons([sym("bcond"), "eq", ".Lr4m_s0"], __th_8)
    __th_10 = cons([sym("cmp-i"), 10, 2], __th_9)
    __th_11 = cons([sym("bcond"), "eq", ".Lr4m_s2"], __th_10)
    __th_12 = cons([sym("cmp-i"), 10, 3], __th_11)
    __th_13 = cons([sym("bcond"), "eq", ".Lr4m_s3"], __th_12)
    __th_14 = cons(xa_r4a_r2(1289682944, 16, 9), __th_13)
    __th_15 = cons([sym("b"), ".Lr4m_ld"], __th_14)
    __th_16 = cons([sym("lbl"), ".Lr4m_s1"], __th_15)
    __th_17 = cons(xa_r4a_r2(1019282432, 16, 9), __th_16)
    __th_18 = cons([sym("b"), ".Lr4m_ld"], __th_17)
    __th_19 = cons([sym("lbl"), ".Lr4m_sm4"], __th_18)
    __th_20 = cons(xa_r4a_r2(1019282432, 16, 9), __th_19)
    __th_21 = cons(xa_r4a_r3(1308622848, 16, 16, 7), __th_20)
    __th_22 = cons([sym("b"), ".Lr4m_ld"], __th_21)
    __th_23 = cons([sym("lbl"), ".Lr4m_sm2"], __th_22)
    __th_24 = cons(xa_r4a_r2(4232086528, 16, 9), __th_23)
    __th_25 = cons(xa_r4a_r3(1308637184, 16, 16, 16), __th_24)
    __th_26 = cons([sym("b"), ".Lr4m_ld"], __th_25)
    __th_27 = cons([sym("lbl"), ".Lr4m_s0"], __th_26)
    __th_28 = cons([sym("ldr-b"), 11, 9, 0], __th_27)
    __th_29 = cons(xa_r4a_r2(1308691456, 16, 11), __th_28)
    __th_30 = cons([sym("b"), ".Lr4m_ld"], __th_29)
    __th_31 = cons([sym("lbl"), ".Lr4m_s2"], __th_30)
    __th_32 = cons(xa_r4a_r2(1289715712, 16, 9), __th_31)
    __th_33 = cons([sym("b"), ".Lr4m_ld"], __th_32)
    __th_34 = cons([sym("lbl"), ".Lr4m_s3"], __th_33)
    __th_35 = cons(xa_r4a_r2(1289699328, 16, 9), __th_34)
    return cons([sym("lbl"), ".Lr4m_ld"], __th_35)

# Accumulate one 16-byte channel `src-v` multiplied by broadcasted `i32` coeff `c-v` into `v0..v3` using scratch `v21..v22,v26..v29`.
# local
def xa_r4a_macc_acc_ch(acc, src_v, c_v):
    __th_1 = acc
    __th_2 = cons(xa_r4a_r2(789095424, 21, src_v), __th_1)
    __th_3 = cons(xa_r4a_r2(1862837248, 22, src_v), __th_2)
    __th_4 = cons(xa_r4a_r2(789619712, 26, 21), __th_3)
    __th_5 = cons([sym("v-mla"), sym("s4"), 0, 26, c_v], __th_4)
    __th_6 = cons(xa_r4a_r2(1863361536, 27, 21), __th_5)
    __th_7 = cons([sym("v-mla"), sym("s4"), 1, 27, c_v], __th_6)
    __th_8 = cons(xa_r4a_r2(789619712, 28, 22), __th_7)
    __th_9 = cons([sym("v-mla"), sym("s4"), 2, 28, c_v], __th_8)
    __th_10 = cons(xa_r4a_r2(1863361536, 29, 22), __th_9)
    return cons([sym("v-mla"), sym("s4"), 3, 29, c_v], __th_10)

# Emit single-pass packed RGB24 (`ld3`) & RGBA (`ld4`) 3-lane NEON fast path for `rt_r4_macc_u8_hw` (all |c_k| <= 65535).
# local
def xa_r4a_macc_rgb_fast(acc):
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
                                                                                                                                                                                                                                                                                                                                                                                                                                                    cons([sym("lbl"), ".Lr4m_racc"], __th_54)
                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons(xa_r4a_r2(1289682944, 16, 9), __th_53))
                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr4m_rld4"], __th_52))
                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("b"), ".Lr4m_racc"], __th_51))
                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons(xa_r4a_r2(1289699328, 16, 9), __th_50))
                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("bcond"), "eq", ".Lr4m_rld4"], __th_49))
                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("cmp-i"), 10, 4], __th_48))
                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("v-mov"), 3, 5], __th_47))
                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("v-mov"), 2, 5], __th_46))
                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("v-mov"), 1, 5], __th_45))
                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("v-mov"), 0, 5], __th_44))
                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr4m_rlp"], __th_43))
                                                                                                                                                                                                                                                                                                                                                    )(cons(xa_r4a_r2(1308888064, 25, 14), __th_42))
                                                                                                                                                                                                                                                                                                                                            )(cons(xa_r4a_r2(1308888064, 24, 13), __th_41))
                                                                                                                                                                                                                                                                                                                                    )(cons(xa_r4a_r2(1308888064, 23, 11), __th_40))
                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr4m_rgo"], __th_39))
                                                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-x"), 14, 2, 16], __th_38))
                                                                                                                                                                                                                                                                                                            )(cons([sym("ldr-x"), 13, 2, 24], __th_37))
                                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-x"), 11, 2, 32], __th_36))
                                                                                                                                                                                                                                                                                            )(cons([sym("mov-rr"), 9, 14], __th_35))
                                                                                                                                                                                                                                                                                    )(cons([sym("bcond"), "ne", ".Lr4m_gen"], __th_34))
                                                                                                                                                                                                                                                                            )(cons([sym("cmp-r"), 9, 11], __th_33))
                                                                                                                                                                                                                                                                    )(cons([sym("add-i"), 11, 14, 2], __th_32))
                                                                                                                                                                                                                                                            )(cons([sym("bcond"), "ne", ".Lr4m_gen"], __th_31))
                                                                                                                                                                                                                                                    )(cons([sym("cmp-r"), 13, 11], __th_30))
                                                                                                                                                                                                                                            )(cons([sym("add-i"), 11, 14, 1], __th_29))
                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr4m_bgr"], __th_28))
                                                                                                                                                                                                                            )(cons([sym("b"), ".Lr4m_rgo"], __th_27))
                                                                                                                                                                                                                    )(cons([sym("ldr-x"), 14, 2, 32], __th_26))
                                                                                                                                                                                                            )(cons([sym("ldr-x"), 13, 2, 24], __th_25))
                                                                                                                                                                                                    )(cons([sym("ldr-x"), 11, 2, 16], __th_24))
                                                                                                                                                                                            )(cons([sym("bcond"), "ne", ".Lr4m_gen"], __th_23))
                                                                                                                                                                                    )(cons([sym("cmp-r"), 14, 11], __th_22))
                                                                                                                                                                            )(cons([sym("add-i"), 11, 9, 2], __th_21))
                                                                                                                                                                    )(cons([sym("bcond"), "ne", ".Lr4m_bgr"], __th_20))
                                                                                                                                                            )(cons([sym("cmp-r"), 13, 11], __th_19))
                                                                                                                                                    )(cons([sym("add-i"), 11, 9, 1], __th_18))
                                                                                                                                            )(cons([sym("ldr-x"), 14, 1, 16], __th_17))
                                                                                                                                    )(cons([sym("ldr-x"), 13, 1, 8], __th_16))
                                                                                                                            )(cons([sym("ldr-x"), 9, 1, 0], __th_15))
                                                                                                                    )(cons([sym("lbl"), ".Lr4m_rchk"], __th_14))
                                                                                                            )(cons([sym("bcond"), "ne", ".Lr4m_gen"], __th_13))
                                                                                                    )(cons([sym("cmp-i"), 10, 4], __th_12))
                                                                                            )(cons([sym("bcond"), "eq", ".Lr4m_rchk"], __th_11))
                                                                                    )(cons([sym("cmp-i"), 10, 3], __th_10))
                                                                            )(cons([sym("bcond"), "ne", ".Lr4m_gen"], __th_9))
                                                                    )(cons([sym("cmp-r"), 10, 11], __th_8))
                                                            )(cons([sym("ldr-x"), 11, 2, 64], __th_7))
                                                    )(cons([sym("bcond"), "ne", ".Lr4m_gen"], __th_6))
                                            )(cons([sym("cmp-r"), 10, 11], __th_5))
                                    )(cons([sym("ldr-x"), 11, 2, 56], __th_4))
                            )(cons([sym("ldr-x"), 10, 2, 48], __th_3))
                    )(cons([sym("bcond"), "ne", ".Lr4m_gen"], __th_2))
            )(cons([sym("cmp-i"), 12, 3], __th_1))
    )(acc)
    a1 = xa_r4a_macc_acc_ch(xa_r4a_macc_acc_ch(xa_r4a_macc_acc_ch(a0, 16, 23), 17, 24), 18, 25)
    __th_1 = a1
    __th_2 = cons(xa_r4a_r3(1319126016, 0, 0, 6), __th_1)
    __th_3 = cons(xa_r4a_r3(1319126016, 1, 1, 6), __th_2)
    __th_4 = cons(xa_r4a_r3(1319126016, 2, 2, 6), __th_3)
    __th_5 = cons(xa_r4a_r3(1319126016, 3, 3, 6), __th_4)
    __th_6 = cons(xa_r4a_r2(241256448, 0, 0), __th_5)
    __th_7 = cons(xa_r4a_r2(1314998272, 0, 1), __th_6)
    __th_8 = cons(xa_r4a_r2(241256448, 2, 2), __th_7)
    __th_9 = cons(xa_r4a_r2(1314998272, 2, 3), __th_8)
    __th_10 = cons(xa_r4a_r2(773924864, 0, 0), __th_9)
    __th_11 = cons(xa_r4a_r2(1847666688, 0, 2), __th_10)
    __th_12 = cons(xa_r4a_r2(1015088128, 0, 0), __th_11)
    __th_13 = cons([sym("sub-i"), 3, 3, 16], __th_12)
    __th_14 = cons([sym("cbnz"), 3, ".Lr4m_rlp"], __th_13)
    __th_15 = cons([sym("b"), ".Lr4m_done"], __th_14)
    return cons([sym("lbl"), ".Lr4m_gen"], __th_15)

# Emit `rt_r4_macc_u8_hw(x0=dst, x1=ptrs, x2=spec, x3=cnt16, x4=mode) -> x0=0`.
# Unified 32-bit NEON `mla.4s` handling all |c_k| <= 65535 and all st_k in {0,1,2,3,4,-2,-4} at 16 B/iter,
# with a single-pass `ld3`/`ld4` fast path for packed 3-channel RGB24/BGR24/RGBA/BGRA.
# local
def xa_r4a_macc_u8_ir(lbl):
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
                                                            cons([sym("ldr-x"), 12, 2, 0], __th_7)
                                                    )(cons(xa_r4a_r2(1308888064, 6, 6), __th_6))
                                            )(cons([sym("sub-r"), 6, 31, 6], __th_5))
                                    )(cons([sym("ldr-x"), 6, 2, 88], __th_4))
                            )(cons(xa_r4a_r2(1308888064, 5, 5), __th_3))
                    )(cons([sym("ldr-x"), 5, 2, 80], __th_2))
            )(cons([sym("sub-i"), 31, 31, 48], __th_1))
    )([[sym("lbl"), lbl]])
    a0b = xa_be_a64_emit_imm64_onto(
        6,
        1012760212052510728,
        xa_be_a64_emit_imm64_onto(5, 434038829347897344, xa_r4a_macc_rgb_fast(a0))
    )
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
                                                                                                                                                                                                    cons([sym("ldr-x"), 10, 15, 48], __th_24)
                                                                                                                                                                                            )(cons([sym("add-r"), 15, 2, 13], __th_23))
                                                                                                                                                                                    )(cons([sym("ldr-x"), 9, 14, 0], __th_22))
                                                                                                                                                                            )(cons([sym("add-r"), 14, 17, 13], __th_21))
                                                                                                                                                                    )(cons([sym("ubfm"), 13, 8, 61, 60], __th_20))
                                                                                                                                                            )(cons([sym("lbl"), ".Lr4m_in"], __th_19))
                                                                                                                                                    )(cons([sym("movz"), 8, 0, 0], __th_18))
                                                                                                                                            )(cons([sym("v-mov"), 3, 5], __th_17))
                                                                                                                                    )(cons([sym("v-mov"), 2, 5], __th_16))
                                                                                                                            )(cons([sym("v-mov"), 1, 5], __th_15))
                                                                                                                    )(cons([sym("v-mov"), 0, 5], __th_14))
                                                                                                            )(cons([sym("lbl"), ".Lr4m_out"], __th_13))
                                                                                                    )(cons([sym("str-x"), 5, 31, 24], __th_12))
                                                                                            )(cons([sym("ldr-x"), 5, 1, 24], __th_11))
                                                                                    )(cons([sym("str-x"), 5, 31, 16], __th_10))
                                                                            )(cons([sym("ldr-x"), 5, 1, 16], __th_9))
                                                                    )(cons([sym("str-x"), 5, 31, 8], __th_8))
                                                            )(cons([sym("ldr-x"), 5, 1, 8], __th_7))
                                                    )(cons([sym("str-x"), 5, 31, 0], __th_6))
                                            )(cons([sym("ldr-x"), 5, 1, 0], __th_5))
                                    )(cons([sym("ldr-q"), 7, 31, 32], __th_4))
                            )(cons([sym("str-x"), 6, 31, 40], __th_3))
                    )(cons([sym("str-x"), 5, 31, 32], __th_2))
            )(cons([sym("add-i"), 17, 31, 0], __th_1))
    )(a0b)
    a2 = xa_r4a_macc_load(a1)
    return reverse((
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
                                                                                                                                                                                                                                                                            (lambda __th_34: cons([sym("ret")], __th_34))(cons([sym("str-x"), 31, 28, 224], __th_33))
                                                                                                                                                                                                                                                                    )(cons([sym("movz"), 0, 0, 0], __th_32))
                                                                                                                                                                                                                                                            )(cons([sym("add-i"), 31, 31, 48], __th_31))
                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr4m_done"], __th_30))
                                                                                                                                                                                                                                            )(cons([sym("cbnz"), 3, ".Lr4m_out"], __th_29))
                                                                                                                                                                                                                                    )(cons([sym("sub-i"), 3, 3, 16], __th_28))
                                                                                                                                                                                                                            )(cons(xa_r4a_r2(1015088128, 0, 0), __th_27))
                                                                                                                                                                                                                    )(cons(xa_r4a_r2(1847666688, 0, 2), __th_26))
                                                                                                                                                                                                            )(cons(xa_r4a_r2(773924864, 0, 0), __th_25))
                                                                                                                                                                                                    )(cons(xa_r4a_r2(1314998272, 2, 3), __th_24))
                                                                                                                                                                                            )(cons(xa_r4a_r2(241256448, 2, 2), __th_23))
                                                                                                                                                                                    )(cons(xa_r4a_r2(1314998272, 0, 1), __th_22))
                                                                                                                                                                            )(cons(xa_r4a_r2(241256448, 0, 0), __th_21))
                                                                                                                                                                    )(cons(xa_r4a_r3(1319126016, 3, 3, 6), __th_20))
                                                                                                                                                            )(cons(xa_r4a_r3(1319126016, 2, 2, 6), __th_19))
                                                                                                                                                    )(cons(xa_r4a_r3(1319126016, 1, 1, 6), __th_18))
                                                                                                                                            )(cons(xa_r4a_r3(1319126016, 0, 0, 6), __th_17))
                                                                                                                                    )(cons([sym("bcond"), "lo", ".Lr4m_in"], __th_16))
                                                                                                                            )(cons([sym("cmp-r"), 8, 12], __th_15))
                                                                                                                    )(cons([sym("add-i"), 8, 8, 1], __th_14))
                                                                                                            )(cons([sym("v-mla"), sym("s4"), 3, 20, 4], __th_13))
                                                                                                    )(cons(xa_r4a_r2(1863361536, 20, 22), __th_12))
                                                                                            )(cons([sym("v-mla"), sym("s4"), 2, 19, 4], __th_11))
                                                                                    )(cons(xa_r4a_r2(789619712, 19, 22), __th_10))
                                                                            )(cons([sym("v-mla"), sym("s4"), 1, 18, 4], __th_9))
                                                                    )(cons(xa_r4a_r2(1863361536, 18, 21), __th_8))
                                                            )(cons([sym("v-mla"), sym("s4"), 0, 17, 4], __th_7))
                                                    )(cons(xa_r4a_r2(789619712, 17, 21), __th_6))
                                            )(cons(xa_r4a_r2(1862837248, 22, 16), __th_5))
                                    )(cons(xa_r4a_r2(789095424, 21, 16), __th_4))
                            )(cons(xa_r4a_r2(1308888064, 4, 11), __th_3))
                    )(cons([sym("ldr-x"), 11, 15, 16], __th_2))
            )(cons([sym("str-x"), 9, 14, 0], __th_1))
    )(a2))

# Emit `rt_r4_resample_h_hw(x0=dst16, x1=src, x2=tidx, x3=tw, x4=toff, x5=params) -> x0=0`.
# NEON ch==4 horizontal resampler with exact 64-bit `smlal`/`smlal2` accumulators + deterministic clamp_i32.
# local
def xa_r4a_resample_h_ir(lbl):
    return reverse((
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
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_74:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_75:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_76:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_77:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (lambda __th_78: cons([sym("ret")], __th_78))(cons([sym("str-x"), 31, 28, 224], __th_77))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("movz"), 0, 0, 0], __th_76))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-i"), 31, 31, 32], __th_75))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr4rh_ok"], __th_74))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("b"), ".Lr4rh_d"], __th_73))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("add-i"), 10, 10, 1], __th_72))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("bcond"), "lo", ".Lr4rh_c"], __th_71))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("cmp-i"), 12, 4], __th_70))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-i"), 12, 12, 1], __th_69))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("str-w"), 15, 14, 0], __th_68))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-r"), 14, 0, 14], __th_67))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("ubfm"), 14, 14, 62, 61], __th_66))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-r"), 14, 14, 12], __th_65))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("ubfm"), 14, 10, 62, 61], __th_64))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr4rh_st"], __th_63))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("mov-rr"), 15, 16], __th_62))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("bcond"), "le", ".Lr4rh_st"], __th_61))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("cmp-r"), 15, 16], __th_60))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("movk"), 16, 65535, 0], __th_59))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("movz"), 16, 32767, 1], __th_58))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr4rh_hi"], __th_57))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("mov-rr"), 15, 16], __th_56))
                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("bcond"), "ge", ".Lr4rh_hi"], __th_55))
                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("cmp-r"), 15, 16], __th_54))
                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("ubfm"), 16, 16, 33, 32], __th_53))
                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("movn"), 16, 0, 0], __th_52))
                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr4rh_cl"], __th_51))
                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("udiv"), 15, 15, 9], __th_50))
                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-r"), 15, 15, 8], __th_49))
                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("ubfm"), 15, 15, 56, 55], __th_48))
                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr4rh_div"], __th_47))
                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("b"), ".Lr4rh_cl"], __th_46))
                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("asrv"), 15, 15, 9], __th_45))
                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("add-r"), 15, 15, 8], __th_44))
                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("cbnz"), 7, ".Lr4rh_div"], __th_43))
                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-x"), 15, 14, 0], __th_42))
                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-r"), 14, 17, 14], __th_41))
                                                                                                                                                                                                                                                                                                                                    )(cons([sym("ubfm"), 14, 12, 61, 60], __th_40))
                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr4rh_c"], __th_39))
                                                                                                                                                                                                                                                                                                                    )(cons([sym("movz"), 12, 0, 0], __th_38))
                                                                                                                                                                                                                                                                                                            )(cons([sym("str-q"), 1, 31, 16], __th_37))
                                                                                                                                                                                                                                                                                                    )(cons([sym("str-q"), 0, 31, 0], __th_36))
                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr4rh_fin"], __th_35))
                                                                                                                                                                                                                                                                                    )(cons([sym("b"), ".Lr4rh_t"], __th_34))
                                                                                                                                                                                                                                                                            )(cons([sym("add-i"), 12, 12, 1], __th_33))
                                                                                                                                                                                                                                                                    )(cons(xa_r4a_r3(1319141376, 1, 2, 3), __th_32))
                                                                                                                                                                                                                                                            )(cons(xa_r4a_r3(245399552, 0, 2, 3), __th_31))
                                                                                                                                                                                                                                                    )(cons(xa_r4a_r2(1308888064, 3, 15), __th_30))
                                                                                                                                                                                                                                            )(cons([sym("ldr-x"), 15, 15, 0], __th_29))
                                                                                                                                                                                                                                    )(cons([sym("add-r"), 15, 3, 14], __th_28))
                                                                                                                                                                                                                            )(cons(xa_r4a_r2(789619712, 2, 2), __th_27))
                                                                                                                                                                                                                    )(cons(xa_r4a_r2(789095424, 2, 2), __th_26))
                                                                                                                                                                                                            )(cons(xa_r4a_r2(3175088128, 2, 15), __th_25))
                                                                                                                                                                                                    )(cons([sym("add-r"), 15, 1, 15], __th_24))
                                                                                                                                                                                            )(cons([sym("ubfm"), 15, 15, 62, 61], __th_23))
                                                                                                                                                                                    )(cons([sym("ldr-x"), 15, 15, 0], __th_22))
                                                                                                                                                                            )(cons([sym("add-r"), 15, 2, 14], __th_21))
                                                                                                                                                                    )(cons([sym("ubfm"), 14, 12, 61, 60], __th_20))
                                                                                                                                                            )(cons([sym("bcond"), "hs", ".Lr4rh_fin"], __th_19))
                                                                                                                                                    )(cons([sym("cmp-r"), 12, 13], __th_18))
                                                                                                                                            )(cons([sym("lbl"), ".Lr4rh_t"], __th_17))
                                                                                                                                    )(cons([sym("v-movi0"), 1], __th_16))
                                                                                                                            )(cons([sym("v-movi0"), 0], __th_15))
                                                                                                                    )(cons([sym("ldr-x"), 13, 11, 8], __th_14))
                                                                                                            )(cons([sym("ldr-x"), 12, 11, 0], __th_13))
                                                                                                    )(cons([sym("add-r"), 11, 4, 11], __th_12))
                                                                                            )(cons([sym("ubfm"), 11, 10, 61, 60], __th_11))
                                                                                    )(cons([sym("bcond"), "hs", ".Lr4rh_ok"], __th_10))
                                                                            )(cons([sym("cmp-r"), 10, 6], __th_9))
                                                                    )(cons([sym("lbl"), ".Lr4rh_d"], __th_8))
                                                            )(cons([sym("movz"), 10, 0, 0], __th_7))
                                                    )(cons([sym("ldr-x"), 9, 5, 32], __th_6))
                                            )(cons([sym("ldr-x"), 8, 5, 24], __th_5))
                                    )(cons([sym("ldr-x"), 7, 5, 16], __th_4))
                            )(cons([sym("ldr-x"), 6, 5, 0], __th_3))
                    )(cons([sym("add-i"), 17, 31, 0], __th_2))
            )(cons([sym("sub-i"), 31, 31, 32], __th_1))
    )([[sym("lbl"), lbl]]))

# Emit `rt_r4_resample_v16_hw(x0=dst, x1=hbuf, x2=hstr, x3=tidx, x4=tw, x5=desc) -> x0=0`.
# NEON vertical resampler with exact 64-bit `smlal`/`smlal2` accumulators for all i32 hbuf values.
# local
def xa_r4a_resample_v16_ir(lbl):
    return reverse((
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
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_74:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (lambda __th_75: cons([sym("ret")], __th_75))(cons([sym("str-x"), 31, 28, 224], __th_74))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("movz"), 0, 0, 0], __th_73))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("add-i"), 31, 31, 32], __th_72))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr4rv_ok"], __th_71))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("b"), ".Lr4rv_k"], __th_70))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-i"), 11, 11, 4], __th_69))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("bcond"), "lo", ".Lr4rv_c"], __th_68))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("cmp-i"), 12, 4], __th_67))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("add-i"), 12, 12, 1], __th_66))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("str-b"), 15, 14, 0], __th_65))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("add-r"), 14, 0, 14], __th_64))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-r"), 14, 11, 12], __th_63))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr4rv_st"], __th_62))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("movz"), 15, 255, 0], __th_61))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("bcond"), "le", ".Lr4rv_st"], __th_60))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("cmp-i"), 15, 255], __th_59))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr4rv_hi"], __th_58))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("movz"), 15, 0, 0], __th_57))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("bcond"), "ge", ".Lr4rv_hi"], __th_56))
                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("cmp-i"), 15, 0], __th_55))
                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr4rv_cl"], __th_54))
                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("udiv"), 15, 15, 10], __th_53))
                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr4rv_dp"], __th_52))
                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("b"), ".Lr4rv_cl"], __th_51))
                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("movz"), 15, 0, 0], __th_50))
                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("bcond"), "gt", ".Lr4rv_dp"], __th_49))
                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("cmp-i"), 15, 0], __th_48))
                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr4rv_div"], __th_47))
                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("b"), ".Lr4rv_cl"], __th_46))
                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("asrv"), 15, 15, 10], __th_45))
                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("cbnz"), 8, ".Lr4rv_div"], __th_44))
                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-r"), 15, 15, 9], __th_43))
                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-x"), 15, 14, 0], __th_42))
                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-r"), 14, 17, 14], __th_41))
                                                                                                                                                                                                                                                                                                                                    )(cons([sym("ubfm"), 14, 12, 61, 60], __th_40))
                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr4rv_c"], __th_39))
                                                                                                                                                                                                                                                                                                                    )(cons([sym("movz"), 12, 0, 0], __th_38))
                                                                                                                                                                                                                                                                                                            )(cons([sym("str-q"), 1, 31, 16], __th_37))
                                                                                                                                                                                                                                                                                                    )(cons([sym("str-q"), 0, 31, 0], __th_36))
                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr4rv_fin"], __th_35))
                                                                                                                                                                                                                                                                                    )(cons([sym("b"), ".Lr4rv_t"], __th_34))
                                                                                                                                                                                                                                                                            )(cons([sym("add-i"), 12, 12, 1], __th_33))
                                                                                                                                                                                                                                                                    )(cons(xa_r4a_r3(1319141376, 1, 2, 3), __th_32))
                                                                                                                                                                                                                                                            )(cons(xa_r4a_r3(245399552, 0, 2, 3), __th_31))
                                                                                                                                                                                                                                                    )(cons(xa_r4a_r2(1308888064, 3, 15), __th_30))
                                                                                                                                                                                                                                            )(cons([sym("ldr-x"), 15, 15, 0], __th_29))
                                                                                                                                                                                                                                    )(cons([sym("add-r"), 15, 4, 14], __th_28))
                                                                                                                                                                                                                            )(cons([sym("ldr-q"), 2, 15, 0], __th_27))
                                                                                                                                                                                                                    )(cons([sym("add-r"), 15, 1, 15], __th_26))
                                                                                                                                                                                                            )(cons([sym("ubfm"), 15, 15, 62, 61], __th_25))
                                                                                                                                                                                                    )(cons([sym("add-r"), 15, 15, 11], __th_24))
                                                                                                                                                                                            )(cons([sym("mul"), 15, 15, 2], __th_23))
                                                                                                                                                                                    )(cons([sym("sub-r"), 15, 15, 7], __th_22))
                                                                                                                                                                            )(cons([sym("ldr-x"), 15, 15, 0], __th_21))
                                                                                                                                                                    )(cons([sym("add-r"), 15, 3, 14], __th_20))
                                                                                                                                                            )(cons([sym("ubfm"), 14, 12, 61, 60], __th_19))
                                                                                                                                                    )(cons([sym("bcond"), "hs", ".Lr4rv_fin"], __th_18))
                                                                                                                                            )(cons([sym("cmp-r"), 12, 13], __th_17))
                                                                                                                                    )(cons([sym("lbl"), ".Lr4rv_t"], __th_16))
                                                                                                                            )(cons([sym("v-movi0"), 1], __th_15))
                                                                                                                    )(cons([sym("v-movi0"), 0], __th_14))
                                                                                                            )(cons([sym("ldr-x"), 13, 5, 24], __th_13))
                                                                                                    )(cons([sym("ldr-x"), 12, 5, 16], __th_12))
                                                                                            )(cons([sym("bcond"), "hs", ".Lr4rv_ok"], __th_11))
                                                                                    )(cons([sym("cmp-r"), 11, 6], __th_10))
                                                                            )(cons([sym("lbl"), ".Lr4rv_k"], __th_9))
                                                                    )(cons([sym("movz"), 11, 0, 0], __th_8))
                                                            )(cons([sym("ldr-x"), 10, 5, 56], __th_7))
                                                    )(cons([sym("ldr-x"), 9, 5, 48], __th_6))
                                            )(cons([sym("ldr-x"), 8, 5, 40], __th_5))
                                    )(cons([sym("ldr-x"), 7, 5, 32], __th_4))
                            )(cons([sym("ldr-x"), 6, 5, 8], __th_3))
                    )(cons([sym("add-i"), 17, 31, 0], __th_2))
            )(cons([sym("sub-i"), 31, 31, 32], __th_1))
    )([[sym("lbl"), lbl]]))

# Dispatch R4 hand-assembled AArch64 NEON `a64-media-hw` routines by name (returns nil if not an R4 leaf).
def xa_a64_r4_media_leaf_ir(fname, lbl):
    if al_equal(fname, "rt_r4_byte_op_hw"):
        return xa_r4a_byte_op_ir(lbl)
    elif al_equal(fname, "rt_r4_swizzle4_hw"):
        return xa_r4a_swizzle4_ir(lbl)
    elif al_equal(fname, "rt_r4_deinterleave_hw"):
        return xa_r4a_deinterleave_ir(lbl)
    elif al_equal(fname, "rt_r4_interleave_hw"):
        return xa_r4a_interleave_ir(lbl)
    elif al_equal(fname, "rt_r4_macc_u8_hw"):
        return xa_r4a_macc_u8_ir(lbl)
    elif al_equal(fname, "rt_r4_resample_h_hw"):
        return xa_r4a_resample_h_ir(lbl)
    elif al_equal(fname, "rt_r4_resample_v16_hw"):
        return xa_r4a_resample_v16_ir(lbl)
    else:
        return xa_a64_r5_media_leaf_ir(fname, lbl)

# Swap an ARMv8 relational condition code for operand-reversed `cmp b, a` (`nil` for non-relational `mi`/`pl`/`vs`/`vc`).
def xa_be_a64_swap_rel_cc(cc):
    if (al_equal(cc, "eq") or al_equal(cc, "e")):
        return "eq"
    elif al_equal(cc, "ne"):
        return "ne"
    elif (al_equal(cc, "lt") or al_equal(cc, "l")):
        return "gt"
    elif (al_equal(cc, "gt") or al_equal(cc, "g")):
        return "lt"
    elif al_equal(cc, "le"):
        return "ge"
    elif al_equal(cc, "ge"):
        return "le"
    elif (al_equal(cc, "lo") or al_equal(cc, "cc") or al_equal(cc, "b")):
        return "hi"
    elif (al_equal(cc, "hi") or al_equal(cc, "a")):
        return "lo"
    elif (al_equal(cc, "ls") or al_equal(cc, "be")):
        return "hs"
    elif (al_equal(cc, "hs") or al_equal(cc, "cs") or al_equal(cc, "ae")):
        return "ls"
    else:
        return None

# Fold `(ubfm/sbfm d rn ...) + (cmp-r d other) + <single rel-CC consumer>` -> `(cmp-r-{lsl|lsr|asr} other rn k) + <swapped consumer>`.
def xa_be_a64_pp_fold_shift_cmp_l(ins, i1, tail_2, lbl_m, lin_m, flag_m, call_use_m, single_ret_p, raw_mv_p):
    if ((tail_2 is None) or (flag_m is None) or (not al_eq(head(i1), sym("cmp-r")))):
        return None
    else:
        d = nth(1, ins)
        rn = nth(2, ins)
        sk = xa_be_a64_peep_shift_kind(ins)
        if ((sk is None) or
            (not (d < 31)) or
            (not (rn < 31)) or
            (not al_equal(nth(1, i1), d)) or
            al_equal(nth(2, i1), d) or
            (not (nth(2, i1) < 31))):
            return None
        else:
            other = nth(2, i1)
            i2 = head(tail_2)
            tail2 = tail(tail_2)
            op2 = head(i2)
            cop = (lambda __xar_k: (sym("cmp-r-lsl") if al_equal(__xar_k, sym("lsl")) else (sym("cmp-r-lsr") if al_equal(__xar_k, sym("lsr")) else sym("cmp-r-asr"))))(head(sk))
            ncmp = [cop, other, rn, tail(sk)]
            if al_eq(op2, sym("bcond")):
                scc = xa_be_a64_swap_rel_cc(nth(1, i2))
                tgt = nth(2, i2)
                if ((not (scc is None)) and
                    al_truthy(xa_be_a64_peep_flags_dead_both_p(tail2, tgt, flag_m)) and
                    al_truthy(xa_be_a64_pp_dead_at_lbl_p(d, tgt, lbl_m, lin_m)) and
                    al_truthy(xa_be_a64_pp_dead_after_p(
                        d,
                        tail2,
                        lbl_m,
                        lin_m,
                        call_use_m,
                        single_ret_p,
                        single_ret_p,
                        raw_mv_p,
                        32
                    ))):
                    return cons([ncmp, [sym("bcond"), scc, tgt]], tail2)
                else:
                    return None
            elif al_eq(op2, sym("cset")):
                scc = xa_be_a64_swap_rel_cc(nth(2, i2))
                if ((not (scc is None)) and
                    al_truthy(xa_be_a64_peep_flags_dead_next_p(tail2, flag_m, 16)) and
                    (al_equal(nth(1, i2), d) or
                        al_truthy(xa_be_a64_pp_dead_after_p(
                            d,
                            tail2,
                            lbl_m,
                            lin_m,
                            call_use_m,
                            single_ret_p,
                            single_ret_p,
                            raw_mv_p,
                            32
                        )))):
                    return cons([ncmp, [sym("cset"), nth(1, i2), scc]], tail2)
                else:
                    return None
            elif (al_eq(op2, sym("csel")) or
                al_eq(op2, sym("csinc")) or
                al_eq(op2, sym("csinv")) or
                al_eq(op2, sym("csneg")) or
                al_eq(op2, sym("fcsel-d"))):
                scc = xa_be_a64_swap_rel_cc(nth(4, i2))
                is_fp = al_eq(op2, sym("fcsel-d"))
                reads_d = (al_bool((not al_truthy(is_fp))) and (al_equal(nth(2, i2), d) or al_equal(nth(3, i2), d)))
                if ((not (scc is None)) and
                    (not al_truthy(reads_d)) and
                    al_truthy(xa_be_a64_peep_flags_dead_next_p(tail2, flag_m, 16)) and
                    (((not al_truthy(is_fp)) and al_equal(nth(1, i2), d)) or
                        al_truthy(xa_be_a64_pp_dead_after_p(
                            d,
                            tail2,
                            lbl_m,
                            lin_m,
                            call_use_m,
                            single_ret_p,
                            single_ret_p,
                            raw_mv_p,
                            32
                        )))):
                    return cons([ncmp, [op2, nth(1, i2), nth(2, i2), nth(3, i2), scc]], tail2)
                else:
                    return None
            else:
                return None

# True when `mid` is a pure non-flag, non-store, non-branch op safe to hoist across `(shift/mul d r1 [r2])`.
# local
def xa_be_a64_pp_g1_sink_mid_p(mid, d, r1, r2):
    op = head(mid)
    return (
        (
            lambda ud:
                (
                    None
                    if al_num_eq(ud, 536870911)
                    else (
                        lambda u, df:
                            (
                                al_bool(al_num_eq((u & al_wrap((1 << (d & 63)))), 0)) and
                                (
                                    al_bool(al_num_eq((df & al_wrap((1 << (d & 63)))), 0)) and
                                    (
                                        al_bool(al_num_eq((df & al_wrap((1 << (r1 & 63)))), 0)) and
                                        (al_bool((r2 < 0)) or al_bool(al_num_eq((df & al_wrap((1 << (r2 & 63)))), 0)))
                                    )
                                )
                            )
                    )((ud & 536870911), (ud >> 29))
                )
        )(xa_be_a64_peep_live_ud(mid, 0, 0, None))
        if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("movz")) or al_equal(__xar_k, sym("movn")) or al_equal(__xar_k, sym("mov-rr")) or al_equal(__xar_k, sym("add-i")) or al_equal(__xar_k, sym("sub-i")) or al_equal(__xar_k, sym("add-i12")) or al_equal(__xar_k, sym("sub-i12")) or al_equal(__xar_k, sym("add-r")) or al_equal(__xar_k, sym("sub-r")) or al_equal(__xar_k, sym("and-r")) or al_equal(__xar_k, sym("bic-r")) or al_equal(__xar_k, sym("orr-r")) or al_equal(__xar_k, sym("eor-r")) or al_equal(__xar_k, sym("orn-r")) or al_equal(__xar_k, sym("and-bm")) or al_equal(__xar_k, sym("and-bm0")) or al_equal(__xar_k, sym("orr-bm")) or al_equal(__xar_k, sym("orr-bm0")) or al_equal(__xar_k, sym("eor-bm")) or al_equal(__xar_k, sym("eor-bm0")) or al_equal(__xar_k, sym("ubfm")) or al_equal(__xar_k, sym("sbfm")) or al_equal(__xar_k, sym("neg-r")) or al_equal(__xar_k, sym("mvn-r")) or al_equal(__xar_k, sym("mul")) or al_equal(__xar_k, sym("lslv")) or al_equal(__xar_k, sym("lsrv")) or al_equal(__xar_k, sym("asrv")) or al_equal(__xar_k, sym("ror-i32")) or al_equal(__xar_k, sym("ror-i64")) or al_equal(__xar_k, sym("ldr-x")) or al_equal(__xar_k, sym("ldur-x")) or al_equal(__xar_k, sym("ldr-w")) or al_equal(__xar_k, sym("ldur-w")) or al_equal(__xar_k, sym("ldrsw-x")) or al_equal(__xar_k, sym("ldursw-x")) or al_equal(__xar_k, sym("ldr-h")) or al_equal(__xar_k, sym("ldur-h")) or al_equal(__xar_k, sym("ldrsh-x")) or al_equal(__xar_k, sym("ldursh-x")) or al_equal(__xar_k, sym("ldr-b")) or al_equal(__xar_k, sym("ldur-b")) or al_equal(__xar_k, sym("ldrsb-x")) or al_equal(__xar_k, sym("ldursb-x")) or al_equal(__xar_k, sym("ldr-d")) or al_equal(__xar_k, sym("ldur-d")) or al_equal(__xar_k, sym("ldr-s")) or al_equal(__xar_k, sym("ldur-s")) or al_equal(__xar_k, sym("ldr-q")) or al_equal(__xar_k, sym("ldur-q")) or al_equal(__xar_k, sym("ldr-rx")) or al_equal(__xar_k, sym("ldr-rw")) or al_equal(__xar_k, sym("ldrsw-rx")) or al_equal(__xar_k, sym("ldr-rh")) or al_equal(__xar_k, sym("ldrsh-rx")) or al_equal(__xar_k, sym("ldr-rb")) or al_equal(__xar_k, sym("ldrsb-rx")) else None))(op))
        else None
    )

# Fold `(mul d ma mb)` + `(add-r/sub-r ...)` into 1-insn `(madd/msub ...)` when `d` is overwritten or dead.
def xa_be_a64_pp_fold_mul_one(ins, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p):
    if (not (al_eq(head(ins), sym("mul")) and
        (al_eq(head(i1), sym("add-r")) or al_eq(head(i1), sym("sub-r"))) and
        (nth(1, ins) < 31) and
        (nth(2, ins) < 31) and
        (nth(3, ins) < 31) and
        (nth(1, i1) < 31) and
        (nth(2, i1) < 31) and
        (nth(3, i1) < 31) and
        (al_equal(nth(1, i1), nth(1, ins)) or
            al_truthy(xa_be_a64_pp_dead_after_p(
                nth(1, ins),
                tail_2,
                lbl_m,
                lin_m,
                call_use_m,
                single_ret_p,
                single_ret_p,
                raw_mv_p,
                32
            ))))):
        return None
    else:
        d = nth(1, ins)
        ma = nth(2, ins)
        mb = nth(3, ins)
        dst = nth(1, i1)
        x = nth(2, i1)
        y = nth(3, i1)
        if (al_eq(head(i1), sym("add-r")) and al_num_eq(x, d) and (not al_num_eq(y, d))):
            return cons([sym("madd"), dst, ma, mb, y], tail_2)
        elif (al_eq(head(i1), sym("add-r")) and al_num_eq(y, d) and (not al_num_eq(x, d))):
            return cons([sym("madd"), dst, ma, mb, x], tail_2)
        elif (al_eq(head(i1), sym("sub-r")) and al_num_eq(y, d) and (not al_num_eq(x, d))):
            return cons([sym("msub"), dst, ma, mb, x], tail_2)
        else:
            return None

# Fold `(mov-rr r s)` into register-offset load OR store `(ldr/str-r* rt rn rm sb)` when `r` is overwritten or dead.
def xa_be_a64_pp_fold_mov_memrx(r, s, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p):
    op1 = head(i1)
    if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("ldr-rx")) or al_equal(__xar_k, sym("ldr-rw")) or al_equal(__xar_k, sym("ldrsw-rx")) or al_equal(__xar_k, sym("ldr-rh")) or al_equal(__xar_k, sym("ldrsh-rx")) or al_equal(__xar_k, sym("ldr-rb")) or al_equal(__xar_k, sym("ldrsb-rx")) else None))(op1)):
        rt = nth(1, i1)
        rn = nth(2, i1)
        rm = nth(3, i1)
        sb = nth(4, i1)
        if ((al_num_eq(rn, r) or al_num_eq(rm, r)) and
            (al_num_eq(rt, r) or
                al_truthy(xa_be_a64_pp_dead_after_p(
                    r,
                    tail_2,
                    lbl_m,
                    lin_m,
                    call_use_m,
                    single_ret_p,
                    single_ret_p,
                    raw_mv_p,
                    32
                )))):
            return cons([op1, rt, (s if al_num_eq(rn, r) else rn), (s if al_num_eq(rm, r) else rm), sb], tail_2)
        else:
            return None
    elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("str-rx")) or al_equal(__xar_k, sym("str-rw")) or al_equal(__xar_k, sym("str-rh")) or al_equal(__xar_k, sym("str-rb")) else None))(op1)):
        rt = nth(1, i1)
        rn = nth(2, i1)
        rm = nth(3, i1)
        sb = nth(4, i1)
        if ((al_num_eq(rt, r) or al_num_eq(rn, r) or al_num_eq(rm, r)) and
            al_truthy(xa_be_a64_pp_dead_after_p(
                r,
                tail_2,
                lbl_m,
                lin_m,
                call_use_m,
                single_ret_p,
                single_ret_p,
                raw_mv_p,
                32
            ))):
            return cons(
                [
                    op1,
                    (s if al_num_eq(rt, r) else rt),
                    (s if al_num_eq(rn, r) else rn),
                    (s if al_num_eq(rm, r) else rm),
                    sb
                ],
                tail_2
            )
        else:
            return None
    else:
        return None

# Single-instruction Wave-2 extensions for `xa-be-a64-pp-ext-rule`: single-bit `and-bm + cbz/cbnz -> tbz/tbnz`,
# all-width `movz 0 + str* -> str* xzr/wzr`, and `movz 0 + cmp-r/eor-bm`.
def xa_be_a64_pp_ext_rule_w2(ins, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p):
    op = head(ins)
    op1 = head(i1)
    if (al_eq(op, sym("and-bm")) and
        al_equal(nth(4, ins), 0) and
        (nth(1, ins) < 31) and
        (nth(2, ins) < 31) and
        (al_eq(op1, sym("cbz")) or al_eq(op1, sym("cbnz"))) and
        al_equal(nth(1, i1), nth(1, ins)) and
        al_truthy(xa_be_a64_pp_dead_at_lbl_p(nth(1, ins), nth(2, i1), lbl_m, lin_m)) and
        al_truthy(xa_be_a64_pp_dead_after_p(
            nth(1, ins),
            tail_2,
            lbl_m,
            lin_m,
            call_use_m,
            single_ret_p,
            single_ret_p,
            raw_mv_p,
            32
        ))):
        bit = (al_wrap((64 - nth(3, ins))) & 63)
        return cons(
            [(sym("tbnz") if al_eq(op1, sym("cbnz")) else sym("tbz")), nth(2, ins), bit, nth(2, i1)],
            tail_2
        )
    elif (al_eq(op, sym("movz")) and
        al_equal(nth(2, ins), 0) and
        al_equal(nth(3, ins), 0) and
        (nth(1, ins) < 29) and
        al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("str-x")) or al_equal(__xar_k, sym("stur-x")) or al_equal(__xar_k, sym("str-w")) or al_equal(__xar_k, sym("stur-w")) or al_equal(__xar_k, sym("str-h")) or al_equal(__xar_k, sym("stur-h")) or al_equal(__xar_k, sym("str-b")) or al_equal(__xar_k, sym("stur-b")) else None))(op1)) and
        al_equal(nth(1, i1), nth(1, ins)) and
        (not al_equal(nth(2, i1), nth(1, ins))) and
        al_truthy(xa_be_a64_pp_dead_after_p(
            nth(1, ins),
            tail_2,
            lbl_m,
            lin_m,
            call_use_m,
            single_ret_p,
            single_ret_p,
            raw_mv_p,
            32
        ))):
        return cons([op1, 31, nth(2, i1), nth(3, i1)], tail_2)
    elif (al_eq(op, sym("movz")) and
        al_equal(nth(2, ins), 0) and
        al_equal(nth(3, ins), 0) and
        (nth(1, ins) < 29) and
        al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("str-rx")) or al_equal(__xar_k, sym("str-rw")) or al_equal(__xar_k, sym("str-rh")) or al_equal(__xar_k, sym("str-rb")) else None))(op1)) and
        al_equal(nth(1, i1), nth(1, ins)) and
        (not al_equal(nth(2, i1), nth(1, ins))) and
        (not al_equal(nth(3, i1), nth(1, ins))) and
        al_truthy(xa_be_a64_pp_dead_after_p(
            nth(1, ins),
            tail_2,
            lbl_m,
            lin_m,
            call_use_m,
            single_ret_p,
            single_ret_p,
            raw_mv_p,
            32
        ))):
        return cons([op1, 31, nth(2, i1), nth(3, i1), nth(4, i1)], tail_2)
    elif (al_eq(op, sym("movz")) and
        al_equal(nth(2, ins), 0) and
        al_equal(nth(3, ins), 0) and
        (nth(1, ins) < 29) and
        al_eq(op1, sym("cmp-r")) and
        al_equal(nth(2, i1), nth(1, ins)) and
        (not al_equal(nth(1, i1), nth(1, ins))) and
        (nth(1, i1) < 31) and
        al_truthy(xa_be_a64_pp_dead_after_p(
            nth(1, ins),
            tail_2,
            lbl_m,
            lin_m,
            call_use_m,
            single_ret_p,
            single_ret_p,
            raw_mv_p,
            32
        ))):
        return cons([sym("cmp-i"), nth(1, i1), 0], tail_2)
    elif (al_eq(op, sym("movz")) and
        al_equal(nth(2, ins), 0) and
        al_equal(nth(3, ins), 0) and
        (nth(1, ins) < 29) and
        (al_eq(op1, sym("eor-bm")) or al_eq(op1, sym("eor-bm0"))) and
        al_equal(nth(2, i1), nth(1, ins)) and
        (nth(1, i1) < 29) and
        (al_equal(nth(1, i1), nth(1, ins)) or
            al_truthy(xa_be_a64_pp_dead_after_p(
                nth(1, ins),
                tail_2,
                lbl_m,
                lin_m,
                call_use_m,
                single_ret_p,
                single_ret_p,
                raw_mv_p,
                32
            )))):
        return cons(
            [
                (sym("orr-bm") if al_eq(op1, sym("eor-bm")) else sym("orr-bm0")),
                nth(1, i1),
                31,
                nth(3, i1),
                nth(4, i1)
            ],
            tail_2
        )
    else:
        return None

# Fold `(cset c cc); <0..2 flag-preserving ops not touching c>; (add-r dst a b)` (where a or b == c) -> `<ops>; (csinc dst other other (inv cc))`.
# local
def xa_be_a64_pp_fold_cset_add(c, cc, xs, mids, rem, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p):
    if (xs is None):
        return None
    else:
        i0 = head(xs)
        tail_2 = tail(xs)
        if (al_eq(head(i0), sym("add-r")) and
            (nth(1, i0) < 31) and
            (nth(2, i0) < 31) and
            (nth(3, i0) < 31) and
            (al_num_eq(nth(2, i0), c) or al_num_eq(nth(3, i0), c))):
            dst = nth(1, i0)
            a = nth(2, i0)
            b = nth(3, i0)
            other = (a if (al_num_eq(b, c) and (not al_num_eq(a, c))) else (b if (al_num_eq(a, c) and (not al_num_eq(b, c))) else -1))
            if ((other >= 0) and
                (al_num_eq(dst, c) or
                    al_truthy(xa_be_a64_pp_dead_after_p(
                        c,
                        tail_2,
                        lbl_m,
                        lin_m,
                        call_use_m,
                        single_ret_p,
                        single_ret_p,
                        raw_mv_p,
                        32
                    )))):
                return cons(
                    xa_append_fast(reverse(mids), [[sym("csinc"), dst, other, other, xa_be_a64_invert_cc(cc)]]),
                    tail_2
                )
            else:
                return None
        elif ((rem > 0) and al_truthy(xa_be_a64_pp_g1_sink_mid_p(i0, c, c, -1))):
            return xa_be_a64_pp_fold_cset_add(c, cc, tail_2, cons(i0, mids), al_wrap((rem - 1)), lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)
        else:
            return None

# Multi-instruction Wave-2 post-peephole fusions: left-operand shifted `cmp`, gap-1 `shift/mul/mov-rr`, and `cset..add -> csinc`.
# Returns `(out-xs . tail)` (strictly shorter than consumed input) or nil.
def xa_be_a64_pp_ext_multi(ins, r1, lbl_m, lin_m, flag_m, call_use_m, single_ret_p, raw_mv_p):
    if (r1 is None):
        return None
    else:
        op = head(ins)
        i1 = head(r1)
        tail_2 = tail(r1)
        if (al_eq(op, sym("cset")) and (nth(1, ins) < 29) and (xa_be_a64_cc_code(nth(2, ins)) < 14)):
            return xa_be_a64_pp_fold_cset_add(nth(1, ins), nth(2, ins), r1, None, 2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)
        elif (al_eq(op, sym("ubfm")) or al_eq(op, sym("sbfm"))):
            cl = xa_be_a64_pp_fold_shift_cmp_l(ins, i1, tail_2, lbl_m, lin_m, flag_m, call_use_m, single_ret_p, raw_mv_p)
            if (not (cl is None)):
                return cl
            elif (pairp(tail_2) and
                (nth(1, ins) < 29) and
                (nth(2, ins) < 29) and
                (not (xa_be_a64_peep_shift_kind(ins) is None)) and
                al_truthy(xa_be_a64_pp_g1_sink_mid_p(i1, nth(1, ins), nth(2, ins), -1))):
                f1 = xa_be_a64_pp_fold_shift_pub(
                    ins,
                    head(tail_2),
                    tail(tail_2),
                    lbl_m,
                    lin_m,
                    call_use_m,
                    single_ret_p,
                    raw_mv_p
                )
                if (not (f1 is None)):
                    return cons([i1, head(f1)], tail(f1))
                else:
                    f2 = xa_be_a64_pp_fold_shift_cmp_l(ins, head(tail_2), tail(tail_2), lbl_m, lin_m, flag_m, call_use_m, single_ret_p, raw_mv_p)
                    if (not (f2 is None)):
                        return cons(cons(i1, head(f2)), tail(f2))
                    else:
                        return None
            else:
                return None
        elif (al_eq(op, sym("mul")) and
            pairp(tail_2) and
            (nth(1, ins) < 29) and
            (nth(2, ins) < 29) and
            (nth(3, ins) < 29) and
            al_truthy(xa_be_a64_pp_g1_sink_mid_p(i1, nth(1, ins), nth(2, ins), nth(3, ins)))):
            fm = xa_be_a64_pp_fold_mul_one(ins, head(tail_2), tail(tail_2), lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)
            if (not (fm is None)):
                return cons([i1, head(fm)], tail(fm))
            else:
                return None
        elif (al_eq(op, sym("mov-rr")) and
            pairp(tail_2) and
            (nth(1, ins) < 29) and
            (nth(2, ins) < 29) and
            (not al_num_eq(nth(1, ins), nth(2, ins))) and
            al_truthy(xa_be_a64_pp_g1_sink_mid_p(i1, nth(1, ins), nth(2, ins), -1))):
            fm = xa_be_a64_pp_fold_mov_memrx(nth(1, ins), nth(2, ins), head(tail_2), tail(tail_2), lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)
            if (not (fm is None)):
                return cons([i1, head(fm)], tail(fm))
            else:
                return None
        else:
            return None

# Fast intra-block reverse/duplicate copy cleanup (`mov A, B; mov B, A` -> `mov A, B`, `mov A, A` -> drop).
# local
def xa_be_a64_pp_clean_rev_mov_loop(xs, prev_d, prev_s, acc, chg):
    if (xs is None):
        if al_truthy(chg):
            return reverse(acc)
        else:
            return None
    else:
        ins = head(xs)
        if (al_eq(head(ins), sym("mov-rr")) and (nth(1, ins) < 31) and (nth(2, ins) < 31)):
            d = nth(1, ins)
            s = nth(2, ins)
            if al_num_eq(d, s):
                return xa_be_a64_pp_clean_rev_mov_loop(tail(xs), prev_d, prev_s, acc, True)
            elif ((prev_d >= 0) and
                ((al_num_eq(d, prev_s) and al_num_eq(s, prev_d)) or
                    (al_num_eq(d, prev_d) and al_num_eq(s, prev_s)))):
                return xa_be_a64_pp_clean_rev_mov_loop(tail(xs), prev_d, prev_s, acc, True)
            else:
                return xa_be_a64_pp_clean_rev_mov_loop(tail(xs), d, s, cons(ins, acc), chg)
        else:
            return xa_be_a64_pp_clean_rev_mov_loop(tail(xs), -1, -1, cons(ins, acc), chg)

# Clean trivial redundant/reverse `mov-rr` pairs exposed by frame-reload forwarding (returns `xs` eq-identical if unchanged).
def xa_be_a64_pp_clean_rev_mov(xs):
    r = xa_be_a64_pp_clean_rev_mov_loop(xs, -1, -1, None, None)
    if (r is None):
        return xs
    else:
        return r

# Gap-1 `ldp` load pairing: `(ldr/ldur r0 b o0); mid; (ldr/ldur r2 b o2)` -> `(ldp-off rlo rhi b q); mid`, or nil.
def xa_be_a64_pp_gap1_load(xs, fp_only, safe_min):
    if (not (pairp(xs) and pairp(tail(xs)) and pairp(tail(tail(xs))))):
        return None
    else:
        i0 = nth(0, xs)
        i1 = nth(1, xs)
        i2 = nth(2, xs)
        tail_2 = tail(tail(tail(xs)))
        m0 = xa_be_a64_peep_mem_info(i0)
        m2 = xa_be_a64_peep_mem_info(i2)
        if (not ((not (m0 is None)) and
            (not (m2 is None)) and
            al_eq(nth(0, m0), sym("x")) and
            al_eq(nth(0, m2), sym("x")) and
            al_truthy(nth(1, m0)) and
            al_truthy(nth(1, m2)) and
            al_num_eq(nth(3, m0), nth(3, m2)))):
            return None
        else:
            r0 = nth(2, m0)
            r2 = nth(2, m2)
            b = nth(3, m0)
            o0 = nth(4, m0)
            o2 = nth(4, m2)
            fwd = al_bool(al_num_eq(o2, al_wrap((o0 + 8))))
            rev = (al_bool((not al_truthy(fwd))) and al_bool(al_num_eq(o0, al_wrap((o2 + 8)))))
            lo = (o0 if al_truthy(fwd) else o2)
            ok_al = (al_bool(al_num_eq((lo & 7), 0)) if al_truthy((fwd if al_truthy(fwd) else rev)) else None)
            q = (al_div(lo, 8) if al_truthy(ok_al) else 999)
            mid_ok = (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            al_or(
                                                                xa_be_a64_peep_pure_reg_mid_p(i1),
                                                                lambda: (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    al_bool((nth(2, i1) < 29)) and
                                                                                    (al_bool((not al_num_eq(nth(2, i1), 16))) and al_bool((not al_num_eq(nth(2, i1), 17))))
                                                                                )
                                                                                if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("str-x")) or al_equal(__xar_k, sym("stur-x")) or al_equal(__xar_k, sym("str-w")) or al_equal(__xar_k, sym("stur-w")) or al_equal(__xar_k, sym("str-h")) or al_equal(__xar_k, sym("stur-h")) or al_equal(__xar_k, sym("str-b")) or al_equal(__xar_k, sym("stur-b")) else None))(head(i1)))
                                                                                else None
                                                                            )
                                                                            if (lo < -16)
                                                                            else None
                                                                        )
                                                                        if (lo >= safe_min)
                                                                        else None
                                                                    )
                                                                    if al_num_eq(b, 29)
                                                                    else None
                                                                )
                                                            )
                                                            if (not al_num_eq(r2, b))
                                                            else None
                                                        )
                                                        if (not al_num_eq(r0, b))
                                                        else None
                                                    )
                                                    if (not al_num_eq(b, 17))
                                                    else None
                                                )
                                                if (not al_num_eq(b, 16))
                                                else None
                                            )
                                            if (b < 30)
                                            else None
                                        )
                                        if (r2 < 29)
                                        else None
                                    )
                                    if (r0 < 29)
                                    else None
                                )
                                if (not al_num_eq(r0, r2))
                                else None
                            )
                            if ((not al_truthy(fp_only)) or al_num_eq(b, 29))
                            else None
                        )
                        if (q <= 63)
                        else None
                    )
                    if (q >= -64)
                    else None
                )
                if al_truthy(ok_al)
                else None
            )
            if (not al_truthy(mid_ok)):
                return None
            else:
                ud = xa_be_a64_peep_live_ud(i1, 0, 0, None)
                if al_num_eq(ud, 536870911):
                    return None
                else:
                    u = (ud & 536870911)
                    df0 = (ud >> 29)
                    df = (
                        (df0 | al_wrap((1 << (nth(1, i1) & 63))))
                        if (al_eq(head(i1), sym("movk")) and (nth(1, i1) < 29))
                        else df0
                    )
                    if (al_num_eq((u & al_wrap((1 << (r2 & 63)))), 0) and
                        al_num_eq((df & al_wrap((1 << (r2 & 63)))), 0) and
                        al_num_eq((df & al_wrap((1 << (b & 63)))), 0)):
                        rlo = (r0 if al_truthy(fwd) else r2)
                        rhi = (r2 if al_truthy(fwd) else r0)
                        return cons(tail_2, [[sym("ldp-off"), rlo, rhi, b, q], i1])
                    else:
                        return None

# Scan up to `rem` straight-line prologue ops for an overwriting `(stur-x/str-x rNew 29 o1|o2)` after `(stp-off rA rB 29 q)`.
# local
def xa_be_a64_dfp_scan(xs, o1, o2, wmask, seen, rem, prev):
    if ((xs is None) or (rem <= 0)):
        return None
    else:
        ins = head(xs)
        op = head(ins)
        if ((al_eq(op, sym("stur-x")) or al_eq(op, sym("str-x"))) and al_equal(nth(2, ins), 29)):
            rv = nth(1, ins)
            off = nth(3, ins)
            if (not al_num_eq((off & 7), 0)):
                return None
            elif ((al_num_eq(off, o1) or al_num_eq(off, o2)) and
                (seen.get(off) is None) and
                (rv < 29) and
                (not al_num_eq(rv, 16)) and
                (not al_num_eq(rv, 17)) and
                al_num_eq((wmask & al_wrap((1 << (rv & 63)))), 0)):
                return [off, rv, xa_rev_prepend(prev, tail(xs))]
            else:
                return xa_be_a64_dfp_scan(tail(xs), o1, o2, wmask, map_put(seen, off, True), al_wrap((rem - 1)), cons(ins, prev))
        elif (al_eq(op, sym("stp-off")) and al_equal(nth(3, ins), 29)):
            s1 = al_wrap((nth(4, ins) * 8))
            return xa_be_a64_dfp_scan(tail(xs), o1, o2, wmask, map_put(map_put(seen, s1, True), al_wrap((s1 + 8)), True), al_wrap((rem - 1)), cons(ins, prev))
        elif (al_eq(op, sym("mov-rr")) and (nth(1, ins) < 29) and (nth(2, ins) < 31)):
            return xa_be_a64_dfp_scan(tail(xs), o1, o2, (wmask | al_wrap((1 << (nth(1, ins) & 63)))), seen, al_wrap((rem - 1)), cons(ins, prev))
        else:
            return None

# Fold dead prologue `nil`-slot stores strictly within the initial frame setup (after `stp-pre 29 30 31 -2; mov-rr 29 31`,
# stopping permanently at the first call/branch/label so post-call `[A-CSP]` GC-slot nil scrubs are NEVER altered).
# local
def xa_be_a64_dfp_loop(xs, safe_min, mode, acc):
    if (xs is None):
        return reverse(acc)
    elif al_num_eq(mode, 2):
        return xa_rev_prepend(acc, xs)
    else:
        ins = head(xs)
        op = head(ins)
        if al_num_eq(mode, 0):
            if (al_eq(op, sym("stp-pre")) and
                al_equal(nth(1, ins), 29) and
                al_equal(nth(2, ins), 30) and
                al_equal(nth(3, ins), 31) and
                pairp(tail(xs)) and
                al_equal(head(tail(xs)), [sym("mov-rr"), 29, 31])):
                return xa_be_a64_dfp_loop(tail(tail(xs)), safe_min, 1, cons(head(tail(xs)), cons(ins, acc)))
            else:
                return xa_be_a64_dfp_loop(tail(xs), safe_min, 0, cons(ins, acc))
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) or al_equal(__xar_k, sym("svc")) or al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("bcond-far")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbnz")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("brk")) else None))(op)):
            return xa_rev_prepend(acc, xs)
        elif (al_eq(op, sym("stp-off")) and al_equal(nth(3, ins), 29)):
            ra = nth(1, ins)
            rb = nth(2, ins)
            q = nth(4, ins)
            o1 = al_wrap((q * 8))
            o2 = al_wrap((o1 + 8))
            c1 = (al_bool(al_num_eq(ra, 16)) and (al_bool((o1 >= safe_min)) and al_bool((o1 < -16))))
            c2 = (al_bool(al_num_eq(rb, 16)) and (al_bool((o2 >= safe_min)) and al_bool((o2 < -16))))
            if (not (al_truthy(c1) or al_truthy(c2))):
                return xa_be_a64_dfp_loop(tail(xs), safe_min, 1, cons(ins, acc))
            else:
                m = xa_be_a64_dfp_scan(tail(xs), (o1 if al_truthy(c1) else 999999), (o2 if al_truthy(c2) else 999999), 0, {}, 10, None)
                if (m is None):
                    return xa_be_a64_dfp_loop(tail(xs), safe_min, 1, cons(ins, acc))
                else:
                    mo = nth(0, m)
                    rv = nth(1, m)
                    nins = [sym("stp-off"), (rv if al_num_eq(mo, o1) else ra), (rv if al_num_eq(mo, o2) else rb), 29, q]
                    return xa_be_a64_dfp_loop(cons(nins, nth(2, m)), safe_min, 1, acc)
        else:
            return xa_be_a64_dfp_loop(tail(xs), safe_min, 1, cons(ins, acc))

# Run entry-prologue-only dead private frame-slot `nil`-store folding when `safe-min < -16` (preserves all post-call `[A-CSP]` scrubs).
def xa_be_a64_pp_fold_dead_fp_st(xs, safe_min):
    if (safe_min >= -16):
        return xs
    else:
        return xa_be_a64_dfp_loop(xs, safe_min, 0, None)

# Build `lbl -> list-of-jump-indices` map across IR vector `v[0..n)`.
def xa_be_a64_cd_jsrc(v, i, n, m):
    if (i >= n):
        return m
    else:
        tgt = xa_be_a64_lh_jmp_tgt(al_vec_ref(v, i))
        return xa_be_a64_cd_jsrc(v, al_wrap((i + 1)), n, (m if (tgt is None) else map_put(m, tgt, cons(i, (m.get(tgt) if (tgt in m) else None)))))

# True when instruction `ins` is a pure non-call, non-store op allowed inside a cold negative-index adjustment block.
# local
def xa_be_a64_cd_op_ok_p(ins):
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, sym("add-r")) or al_equal(__xar_case_k, sym("sub-r")) or al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("sub-i")) or al_equal(__xar_case_k, sym("cmp-r")) or al_equal(__xar_case_k, sym("cmp-i")) or al_equal(__xar_case_k, sym("cmn-i")) or al_equal(__xar_case_k, sym("mov-rr")) or al_equal(__xar_case_k, sym("ubfm")) or al_equal(__xar_case_k, sym("sbfm")) or al_equal(__xar_case_k, sym("and-bm")) or al_equal(__xar_case_k, sym("and-bm0")) or al_equal(__xar_case_k, sym("orr-bm")) or al_equal(__xar_case_k, sym("orr-bm0")) or al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movn")):
        return True
    else:
        return None

# True when instruction `ins` is an unconditional terminator preventing fallthrough into the following label.
# local
def xa_be_a64_cd_uncond_p(ins):
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("b-far")) or al_equal(__xar_case_k, sym("ret")) or al_equal(__xar_case_k, sym("br")) or al_equal(__xar_case_k, sym("brk")):
        return True
    else:
        return None

# Walk backward from `k` (up to `rem` steps) to find the opening `(lbl clbl)` of a pure cold side-block, accumulating `(use . def)`.
# local
def xa_be_a64_cd_scan_back(v, k, rem, u_m, d_m):
    if ((k < 0) or (rem <= 0)):
        return None
    elif al_eq(head(al_vec_ref(v, k)), sym("lbl")):
        if ((k > 0) and al_truthy(xa_be_a64_cd_uncond_p(al_vec_ref(v, al_wrap((k - 1)))))):
            return [head(tail(al_vec_ref(v, k))), u_m, d_m]
        else:
            return None
    elif al_truthy(xa_be_a64_cd_op_ok_p(al_vec_ref(v, k))):
        ud = xa_be_a64_peep_live_ud(al_vec_ref(v, k), 0, 0, None)
        if al_num_eq(ud, 536870911):
            return None
        else:
            return xa_be_a64_cd_scan_back(v, al_wrap((k - 1)), al_wrap((rem - 1)), (u_m | (ud & 536870911)), (d_m | (ud >> 29)))
    else:
        return None

# Verify external jump `j` targeting `ret-pos` in `[in-s..in-e]` is a single-entry pure cold diamond entered strictly
# from `[in-s..src-hi]`. Returns `(list use-m def-m ft-tgt)` or nil.
def xa_be_a64_cold_diam_info(v, j, n, in_s, src_hi, jcnt, jsrc):
    jins = al_vec_ref(v, j)
    jud = xa_be_a64_peep_live_ud(jins, 0, 0, None)
    sb = (
        None
        if al_num_eq(jud, 536870911)
        else xa_be_a64_cd_scan_back(v, al_wrap((j - 1)), 8, (jud & 536870911), (jud >> 29))
    )
    if (sb is None):
        return None
    else:
        clbl = nth(0, sb)
        srcs = (jsrc.get(clbl) if (clbl in jsrc) else None)
        if (not ((clbl in jcnt) and
            al_num_eq(jcnt.get(clbl), 1) and
            pairp(srcs) and
            (tail(srcs) is None) and
            (head(srcs) >= in_s) and
            (head(srcs) <= src_hi))):
            return None
        else:
            jop = head(jins)
            if al_eq(jop, sym("b")):
                return [nth(1, sb), nth(2, sb), None]
            elif ((al_wrap((j + 1)) < n) and al_eq(head(al_vec_ref(v, al_wrap((j + 1)))), sym("b"))):
                return [nth(1, sb), nth(2, sb), head(tail(al_vec_ref(v, al_wrap((j + 1)))))]
            elif ((al_wrap((j + 2)) < n) and
                al_eq(head(al_vec_ref(v, al_wrap((j + 1)))), sym("bl")) and
                al_truthy(xa_be_a64_compact_exit_trap_p(head(tail(al_vec_ref(v, al_wrap((j + 1))))))) and
                al_eq(head(al_vec_ref(v, al_wrap((j + 2)))), sym("brk"))):
                return [nth(1, sb), nth(2, sb), None]
            else:
                return None

# Verify every jump in `js` targeting a label inside `[in-s..in-e]` is either internal or a valid pure cold diamond.
# Returns `(list extra-use extra-def extra-ex-m)` or nil.
def xa_be_a64_cd_check_jumps(v, js, n, in_s, in_e, src_hi, jcnt, jsrc, lbl_m, lin_m, eu, ed, ex):
    if (js is None):
        return [eu, ed, ex]
    else:
        j = head(js)
        if ((j >= in_s) and (j <= in_e)):
            return xa_be_a64_cd_check_jumps(v, tail(js), n, in_s, in_e, src_hi, jcnt, jsrc, lbl_m, lin_m, eu, ed, ex)
        else:
            ci = xa_be_a64_cold_diam_info(v, j, n, in_s, src_hi, jcnt, jsrc)
            if (ci is None):
                return None
            else:
                et = nth(2, ci)
                return xa_be_a64_cd_check_jumps(v, tail(js), n, in_s, in_e, src_hi, jcnt, jsrc, lbl_m, lin_m, (eu | nth(0, ci)), (ed | nth(1, ci)), (ex if (et is None) else (ex | xa_be_a64_lh_live_at(et, lbl_m, lin_m))))

# Verify every label in `llist` inside `[h..be]` receives jumps ONLY from `[h..be]` or valid pure cold diamonds.
def xa_be_a64_lh_check_entries(v, llist, n, h, be, jcnt, jsrc, lbl_m, lin_m, eu, ed, ex):
    if (llist is None):
        return [eu, ed, ex]
    else:
        l = head(llist)
        js = (jsrc.get(l) if (l in jsrc) else None)
        r = xa_be_a64_cd_check_jumps(v, js, n, h, be, be, jcnt, jsrc, lbl_m, lin_m, eu, ed, ex)
        if (r is None):
            return None
        else:
            return xa_be_a64_lh_check_entries(v, tail(llist), n, h, be, jcnt, jsrc, lbl_m, lin_m, nth(0, r), nth(1, r), nth(2, r))

# True when instruction `ins` terminates a call-free segment (allows `lbl` when verified as a cold diamond).
# local
def xa_be_a64_sb_barrier_p(ins):
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, sym("bl")) or al_equal(__xar_case_k, sym("blr")) or al_equal(__xar_case_k, sym("svc")) or al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("b-far")) or al_equal(__xar_case_k, sym("br")) or al_equal(__xar_case_k, sym("ret")) or al_equal(__xar_case_k, sym("brk")) or al_equal(__xar_case_k, sym("stp-pre")) or al_equal(__xar_case_k, sym("ldp-post")) or al_equal(__xar_case_k, sym("adr-lbl")) or al_equal(__xar_case_k, sym("adr-lbl-add")) or al_equal(__xar_case_k, sym("adr-ldr-x")) or al_equal(__xar_case_k, sym("adr-str-x")):
        return True
    else:
        return None

# Compute OR of all `use|def` GPR masks and non-diamond conditional-branch target live-in masks across `v[i..end]`,
# including cold-diamond `use|def|exit` masks for any verified cold-diamond `(lbl ...)` inside `[i..end]`.
# local
def xa_be_a64_sb_busy(v, i, end, n, seg_s, jcnt, jsrc, lbl_m, lin_m, mask):
    if (i > end):
        return mask
    else:
        ins = al_vec_ref(v, i)
        if al_eq(head(ins), sym("lbl")):
            l = head(tail(ins))
            js = (jsrc.get(l) if (l in jsrc) else None)
            ci = xa_be_a64_cd_check_jumps(v, js, n, seg_s, end, al_wrap((i - 1)), jcnt, jsrc, lbl_m, lin_m, 0, 0, 0)
            if (ci is None):
                return 536870911
            else:
                return xa_be_a64_sb_busy(v, al_wrap((i + 1)), end, n, seg_s, jcnt, jsrc, lbl_m, lin_m, (mask | (nth(0, ci) | (nth(1, ci) | nth(2, ci)))))
        else:
            ud = xa_be_a64_peep_live_ud(ins, 0, 0, None)
            if al_num_eq(ud, 536870911):
                return 536870911
            else:
                u = (ud & 536870911)
                d0 = (ud >> 29)
                d = (
                    (d0 | al_wrap((1 << (nth(1, ins) & 63))))
                    if (al_eq(head(ins), sym("movk")) and (nth(1, ins) < 29))
                    else d0
                )
                tgt = xa_be_a64_lh_jmp_tgt(ins)
                tm = (0 if (tgt is None) else xa_be_a64_lh_live_at(tgt, lbl_m, lin_m))
                return xa_be_a64_sb_busy(v, al_wrap((i + 1)), end, n, seg_s, jcnt, jsrc, lbl_m, lin_m, (mask | (u | (d | tm))))

# True when `base` is never written anywhere in `v[i..end]` or in any cold diamond re-entering `v[i..end]`.
# local
def xa_be_a64_sb_base_inv_p(v, i, end, n, seg_s, jcnt, jsrc, lbl_m, lin_m, base):
    if (i > end):
        return True
    else:
        ins = al_vec_ref(v, i)
        if al_eq(head(ins), sym("lbl")):
            l = head(tail(ins))
            js = (jsrc.get(l) if (l in jsrc) else None)
            ci = xa_be_a64_cd_check_jumps(v, js, n, seg_s, end, al_wrap((i - 1)), jcnt, jsrc, lbl_m, lin_m, 0, 0, 0)
            if ((ci is None) or (not al_num_eq((nth(1, ci) & al_wrap((1 << (base & 63)))), 0))):
                return None
            else:
                return xa_be_a64_sb_base_inv_p(v, al_wrap((i + 1)), end, n, seg_s, jcnt, jsrc, lbl_m, lin_m, base)
        else:
            ud = xa_be_a64_peep_live_ud(ins, 0, 0, None)
            if al_num_eq(ud, 536870911):
                return None
            else:
                d0 = (ud >> 29)
                d = (
                    (d0 | al_wrap((1 << (nth(1, ins) & 63))))
                    if (al_eq(head(ins), sym("movk")) and (nth(1, ins) < 29))
                    else d0
                )
                if (not al_num_eq((d & al_wrap((1 << (base & 63)))), 0)):
                    return None
                else:
                    return xa_be_a64_sb_base_inv_p(v, al_wrap((i + 1)), end, n, seg_s, jcnt, jsrc, lbl_m, lin_m, base)

# Flush active runs matching `def-m` (`def-m < 0` flushes all) into `done` when they have `>= 2` positions.
# local
def xa_be_a64_sb_flush(ks, def_m, active, done):
    if (ks is None):
        return cons(active, done)
    else:
        k = head(ks)
        ent = active.get(k)
        base = head(ent)
        ps = tail(ent)
        hit = (al_bool((def_m < 0)) or al_bool((not al_num_eq((def_m & al_wrap((1 << (base & 63)))), 0))))
        if (not al_truthy(hit)):
            return xa_be_a64_sb_flush(tail(ks), def_m, active, done)
        else:
            done1 = (cons(cons(base, reverse(ps)), done) if (pairp(ps) and pairp(tail(ps))) else done)
            return xa_be_a64_sb_flush(tail(ks), def_m, map_del(active, k), done1)

# Scan segment `v[i..end]` collecting candidate `(op base disp)` runs `(base . asc-pos-list)`, breaking on base writes.
# local
def xa_be_a64_sb_collect(v, i, end, n, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, active, done):
    if (i > end):
        return tail(xa_be_a64_sb_flush(map_keys(active), -1, active, done))
    else:
        ins = al_vec_ref(v, i)
        op = head(ins)
        ud = xa_be_a64_peep_live_ud(ins, 0, 0, None)
        d0 = (536870911 if al_num_eq(ud, 536870911) else (ud >> 29))
        d = (
            (d0 | al_wrap((1 << (nth(1, ins) & 63))))
            if ((not al_num_eq(ud, 536870911)) and al_eq(op, sym("movk")) and (nth(1, ins) < 29))
            else d0
        )
        hit = (
            (
                (
                    (
                        (
                            (
                                (
                                    lambda nx:
                                        (
                                            (
                                                (
                                                    (
                                                        al_or(
                                                            (
                                                                al_equal(nth(1, nx), 16)
                                                                if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("ldr-rx")) or al_equal(__xar_k, sym("ldr-rw")) or al_equal(__xar_k, sym("ldrsw-rx")) or al_equal(__xar_k, sym("ldr-rh")) or al_equal(__xar_k, sym("ldrsh-rx")) or al_equal(__xar_k, sym("ldr-rb")) or al_equal(__xar_k, sym("ldrsb-rx")) else None))(head(nx)))
                                                                else None
                                                            ),
                                                            lambda: (
                                                                lambda p2:
                                                                    (
                                                                        lambda e2:
                                                                            xa_be_a64_pp_dead_after_p(
                                                                                16,
                                                                                xa_air_opt_lv_vec_to_list(v, p2, e2, None),
                                                                                lbl_m,
                                                                                lin_m,
                                                                                call_use_m,
                                                                                single_ret_p,
                                                                                single_ret_p,
                                                                                raw_mv_p,
                                                                                128
                                                                            )
                                                                    )((al_wrap((p2 + 130)) if (al_wrap((p2 + 130)) < n) else n))
                                                            )(al_wrap((i + 2)))
                                                        )
                                                        if ((not al_truthy(xa_be_a64_lh_regoff_st_p(head(nx)))) or (not al_equal(nth(1, nx), 16)))
                                                        else None
                                                    )
                                                    if (not al_equal(nth(3, nx), 16))
                                                    else None
                                                )
                                                if al_equal(nth(2, nx), 16)
                                                else None
                                            )
                                            if al_truthy(xa_be_a64_lh_regoff_op_p(head(nx)))
                                            else None
                                        )
                                )(al_vec_ref(v, al_wrap((i + 1))))
                                if (i < end)
                                else None
                            )
                            if (not al_num_eq(nth(2, ins), 17))
                            else None
                        )
                        if (not al_num_eq(nth(2, ins), 16))
                        else None
                    )
                    if (nth(2, ins) < 29)
                    else None
                )
                if al_equal(nth(1, ins), 16)
                else None
            )
            if (al_eq(op, sym("add-i")) or al_eq(op, sym("sub-i")))
            else None
        )
        if al_truthy(hit):
            base = nth(2, ins)
            disp = nth(3, ins)
            k = (("+" if al_eq(op, sym("add-i")) else "-") + (str(base) + (":" + str(disp))))
            prev = active.get(k)
            ps1 = cons(i, (None if (prev is None) else tail(prev)))
            nx = al_vec_ref(v, al_wrap((i + 1)))
            nx_ud = xa_be_a64_peep_live_ud(nx, 0, 0, None)
            nx_d = (536870911 if al_num_eq(nx_ud, 536870911) else (nx_ud >> 29))
            a1 = map_put(active, k, cons(base, ps1))
            fl = xa_be_a64_sb_flush(map_keys(a1), nx_d, a1, done)
            return xa_be_a64_sb_collect(v, al_wrap((i + 2)), end, n, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, head(fl), tail(fl))
        else:
            fl = (
                cons(active, done)
                if al_num_eq(d, 0)
                else xa_be_a64_sb_flush(map_keys(active), d, active, done)
            )
            return xa_be_a64_sb_collect(v, al_wrap((i + 1)), end, n, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, head(fl), tail(fl))

# Find first caller-saved GPR `r in [0..15]` not in `busy-m` and proven dead after non-empty `tail`.
# local
def xa_be_a64_sb_find_free(r, busy_m, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p):
    if ((r >= 16) or (tail_2 is None)):
        return -1
    elif (al_num_eq((busy_m & al_wrap((1 << (r & 63)))), 0) and
        al_truthy(xa_be_a64_pp_dead_after_p(
            r,
            tail_2,
            lbl_m,
            lin_m,
            call_use_m,
            single_ret_p,
            single_ret_p,
            raw_mv_p,
            32
        ))):
        return r
    else:
        return xa_be_a64_sb_find_free(al_wrap((r + 1)), busy_m, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)

# Assign free caller-saved GPRs `x0..x15` to collected segment runs, returning `(list first-m drop-m seg-used)`.
# local
def xa_be_a64_sb_assign(runs, v, n, seg_s, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, seg_used, first_m, drop_m):
    if (runs is None):
        return [first_m, drop_m, seg_used]
    else:
        run = head(runs)
        base = head(run)
        ps = tail(run)
        p0 = head(ps)
        pl = xa_word_ziv_last(ps)
        if (not al_truthy(xa_be_a64_sb_base_inv_p(v, p0, pl, n, p0, jcnt, jsrc, lbl_m, lin_m, base))):
            return xa_be_a64_sb_assign(tail(runs), v, n, seg_s, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, seg_used, first_m, drop_m)
        else:
            busy = (seg_used | xa_be_a64_sb_busy(v, p0, al_wrap((pl + 1)), n, p0, jcnt, jsrc, lbl_m, lin_m, 0))
            p2 = al_wrap((pl + 2))
            e2 = (al_wrap((p2 + 36)) if (al_wrap((p2 + 36)) < n) else n)
            tail_2 = (xa_air_opt_lv_vec_to_list(v, p2, e2, None) if (p2 < n) else None)
            xt = xa_be_a64_sb_find_free(0, busy, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)
            if (xt < 0):
                return xa_be_a64_sb_assign(tail(runs), v, n, seg_s, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, seg_used, first_m, drop_m)
            else:
                return xa_be_a64_sb_assign(tail(runs), v, n, seg_s, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, (seg_used | al_wrap((1 << (xt & 63)))), map_put(first_m, p0, xt), xa_air_sroa_clo_alias_ps(tail(ps), xt, drop_m))

# Find end index of the maximal barrier-free segment starting at `seg-s`, crossing only unreferenced or cold-diamond labels.
# local
def xa_be_a64_sb_seg_end(v, i, seg_s, n, jcnt, jsrc, lbl_m, lin_m):
    if (i >= n):
        return al_wrap((i - 1))
    elif al_truthy(xa_be_a64_sb_barrier_p(al_vec_ref(v, i))):
        return al_wrap((i - 1))
    elif ((i > seg_s) and al_eq(head(al_vec_ref(v, i)), sym("lbl"))):
        l = head(tail(al_vec_ref(v, i)))
        js = (jsrc.get(l) if (l in jsrc) else None)
        if ((js is None) or
            (not (xa_be_a64_cd_check_jumps(v, js, n, seg_s, al_wrap((i - 1)), al_wrap((i - 1)), jcnt, jsrc, lbl_m, lin_m, 0, 0, 0) is None))):
            return xa_be_a64_sb_seg_end(v, al_wrap((i + 1)), seg_s, n, jcnt, jsrc, lbl_m, lin_m)
        else:
            return al_wrap((i - 1))
    else:
        return xa_be_a64_sb_seg_end(v, al_wrap((i + 1)), seg_s, n, jcnt, jsrc, lbl_m, lin_m)

# Walk all call-free segments of `v[0..n)` (crossing verified cold negative-index diamonds) collecting `(first-m . drop-m)`.
# local
def xa_be_a64_sb_walk(v, i, n, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, first_m, drop_m):
    if (i >= n):
        return cons(first_m, drop_m)
    elif al_truthy(xa_be_a64_sb_barrier_p(al_vec_ref(v, i))):
        return xa_be_a64_sb_walk(v, al_wrap((i + 1)), n, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, first_m, drop_m)
    else:
        e = xa_be_a64_sb_seg_end(v, i, i, n, jcnt, jsrc, lbl_m, lin_m)
        if (al_wrap((e - i)) < 3):
            return xa_be_a64_sb_walk(v, al_wrap((e + 1)), n, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, first_m, drop_m)
        else:
            runs = xa_be_a64_sb_collect(v, i, e, n, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, {}, None)
            if (runs is None):
                return xa_be_a64_sb_walk(v, al_wrap((e + 1)), n, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, first_m, drop_m)
            else:
                as_ = xa_be_a64_sb_assign(runs, v, n, i, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, 0, first_m, drop_m)
                return xa_be_a64_sb_walk(v, al_wrap((e + 1)), n, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, nth(0, as_), nth(1, as_))

# Emit rewritten IR from `v[0..n)` using `(first-m, drop-m)`.
# local
def xa_be_a64_sb_emit(v, i, n, first_m, drop_m, acc):
    if (i >= n):
        return reverse(acc)
    else:
        ins = al_vec_ref(v, i)
        if ((i in first_m) and (al_wrap((i + 1)) < n)):
            xt = first_m.get(i)
            nx = al_vec_ref(v, al_wrap((i + 1)))
            return xa_be_a64_sb_emit(v, al_wrap((i + 2)), n, first_m, drop_m, cons(
                [head(nx), nth(1, nx), xt, nth(3, nx), nth(4, nx)],
                cons([head(ins), xt, nth(2, ins), nth(3, ins)], acc)
            ))
        elif ((i in drop_m) and (al_wrap((i + 1)) < n)):
            xt = drop_m.get(i)
            nx = al_vec_ref(v, al_wrap((i + 1)))
            return xa_be_a64_sb_emit(v, al_wrap((i + 2)), n, first_m, drop_m, cons([head(nx), nth(1, nx), xt, nth(3, nx), nth(4, nx)], acc))
        else:
            return xa_be_a64_sb_emit(v, al_wrap((i + 1)), n, first_m, drop_m, cons(ins, acc))

# Intra-segment call-free base-offset hoisting across verified cold negative-index diamonds (100% veneer-safe & GC-safe).
def xa_be_a64_pp_hoist_seg_base(ir, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p):
    v = xa_air_list_to_vec(ir)
    n = al_len(v)
    if (n < 6):
        return ir
    else:
        ix = xa_be_a64_lh_index_pub(v, 0, n, {}, {})
        jsrc = xa_be_a64_cd_jsrc(v, 0, n, {})
        rw = xa_be_a64_sb_walk(v, 0, n, tail(ix), jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, {}, {})
        if al_num_eq(al_len(head(rw)), 0):
            return ir
        else:
            return xa_be_a64_sb_emit(v, 0, n, head(rw), tail(rw), None)

# Emit AArch64 VP8 32-bit big-endian bool refill (`rev w0, w0`) into MSB-aligned (x24=val, x26=bits, x23=src_p, x22=s_lim).
# local
def xa_r5a_vp8_refill(minb, leof, lbl, acc):
    __th_1 = acc
    __th_2 = cons([sym("cmp-i"), 26, minb], __th_1)
    __th_3 = cons([sym("bcond"), "ge", lbl], __th_2)
    __th_4 = cons([sym("cmp-r"), 23, 22], __th_3)
    __th_5 = cons([sym("bcond"), "hi", leof], __th_4)
    __th_6 = cons([sym("ldr-w"), 0, 23, 0], __th_5)
    __th_7 = cons([sym("raw-u32"), 1522534400], __th_6)
    __th_8 = cons([sym("movz"), 1, 24, 0], __th_7)
    __th_9 = cons([sym("sub-r"), 1, 1, 26], __th_8)
    __th_10 = cons([sym("lslv"), 0, 0, 1], __th_9)
    __th_11 = cons([sym("orr-r"), 24, 24, 0], __th_10)
    __th_12 = cons([sym("add-i"), 26, 26, 32], __th_11)
    __th_13 = cons([sym("add-i"), 23, 23, 4], __th_12)
    return cons([sym("lbl"), lbl], __th_13)

# Emit cold 2-insn refill check calling shared `.Lr5a_vd_rf32` stub (saves 40B/site on rare >1/CAT/sign paths).
# local
def xa_r5a_vp8_refill_c(minb, lbl, acc):
    __th_1 = acc
    __th_2 = cons([sym("cmp-i"), 26, minb], __th_1)
    __th_3 = cons([sym("bcond"), "ge", lbl], __th_2)
    __th_4 = cons([sym("bl"), ".Lr5a_vd_rf32"], __th_3)
    return cons([sym("lbl"), lbl], __th_4)

# Emit single-branch ARMv8 VP8 bool bit decode using fused `subs x2, x24, x1, lsl #56` + 1-cycle `clz`.
# Input: x0=prob (0..255); jumps to lzero on bit=0, falls through on bit=1. Clobbers x0, x1, x2.
# local
def xa_r5a_vp8_bit_j0(lzero, lone, acc):
    __th_1 = acc
    __th_2 = cons([sym("mul"), 0, 0, 25], __th_1)
    __th_3 = cons([sym("ubfm"), 0, 0, 8, 63], __th_2)
    __th_4 = cons([sym("add-i"), 1, 0, 1], __th_3)
    __th_5 = cons([sym("raw-u32"), 3942769410], __th_4)
    __th_6 = cons([sym("bcond"), "hs", lone], __th_5)
    __th_7 = cons([sym("raw-u32"), 1522536482], __th_6)
    __th_8 = cons([sym("sub-i"), 2, 2, 24], __th_7)
    __th_9 = cons([sym("lslv"), 25, 1, 2], __th_8)
    __th_10 = cons([sym("sub-i"), 25, 25, 1], __th_9)
    __th_11 = cons([sym("lslv"), 24, 24, 2], __th_10)
    __th_12 = cons([sym("sub-r"), 26, 26, 2], __th_11)
    __th_13 = cons([sym("b"), lzero], __th_12)
    __th_14 = cons([sym("lbl"), lone], __th_13)
    __th_15 = cons([sym("mov-rr"), 24, 2], __th_14)
    __th_16 = cons([sym("sub-r"), 25, 25, 0], __th_15)
    __th_17 = cons([sym("raw-u32"), 1522537249], __th_16)
    __th_18 = cons([sym("sub-i"), 1, 1, 24], __th_17)
    __th_19 = cons([sym("lslv"), 25, 25, 1], __th_18)
    __th_20 = cons([sym("sub-i"), 25, 25, 1], __th_19)
    __th_21 = cons([sym("lslv"), 24, 24, 1], __th_20)
    return cons([sym("sub-r"), 26, 26, 1], __th_21)

# Emit mirror single-branch ARMv8 VP8 bool bit decode: jumps to lone on bit=1, falls through on bit=0. Clobbers x0, x1, x2.
# local
def xa_r5a_vp8_bit_j1(lone, lzero, acc):
    __th_1 = acc
    __th_2 = cons([sym("mul"), 0, 0, 25], __th_1)
    __th_3 = cons([sym("ubfm"), 0, 0, 8, 63], __th_2)
    __th_4 = cons([sym("add-i"), 1, 0, 1], __th_3)
    __th_5 = cons([sym("raw-u32"), 3942769410], __th_4)
    __th_6 = cons([sym("bcond"), "lo", lzero], __th_5)
    __th_7 = cons([sym("mov-rr"), 24, 2], __th_6)
    __th_8 = cons([sym("sub-r"), 25, 25, 0], __th_7)
    __th_9 = cons([sym("raw-u32"), 1522537249], __th_8)
    __th_10 = cons([sym("sub-i"), 1, 1, 24], __th_9)
    __th_11 = cons([sym("lslv"), 25, 25, 1], __th_10)
    __th_12 = cons([sym("sub-i"), 25, 25, 1], __th_11)
    __th_13 = cons([sym("lslv"), 24, 24, 1], __th_12)
    __th_14 = cons([sym("sub-r"), 26, 26, 1], __th_13)
    __th_15 = cons([sym("b"), lone], __th_14)
    __th_16 = cons([sym("lbl"), lzero], __th_15)
    __th_17 = cons([sym("raw-u32"), 1522536482], __th_16)
    __th_18 = cons([sym("sub-i"), 2, 2, 24], __th_17)
    __th_19 = cons([sym("lslv"), 25, 1, 2], __th_18)
    __th_20 = cons([sym("sub-i"), 25, 25, 1], __th_19)
    __th_21 = cons([sym("lslv"), 24, 24, 2], __th_20)
    return cons([sym("sub-r"), 26, 26, 2], __th_21)

# Helper: save or restore consecutive GP registers r0..r1 at [sp + off] (+8 each).
# local
def xa_r5a_lpf16_sp_regs(op, r0, r1, off, acc):
    if (r0 > r1):
        return acc
    else:
        return xa_r5a_lpf16_sp_regs(op, (r0 + 1), r1, (off + 8), cons([op, r0, 31, off], acc))

# Emit AArch64 whole-row VP8 Partition 0 intra-mode bool decoder `.Lr5a_vp8_p0` (`rt_r5_vp8_lpf_hw` bits16..19 == 9).
# Entry: x0=0x90000|(send<<20), x1=v8tab, x2=s_base, x3=p0_off. Writes meta[mb_w*20] into v8tab[1456..], atomic top commit!
def xa_r5a_vp8_p0_row_onto(acc):
    __th_1 = acc
    __th_2 = cons([sym("lbl"), ".Lr5a_vp8_p0"], __th_1)
    __th_3 = cons([sym("sub-i"), 31, 31, 144], __th_2)
    __th_4 = xa_r5a_lpf16_sp_regs(sym("str-x"), 19, 27, 64, __th_3)
    __th_5 = cons([sym("mov-rr"), 19, 1], __th_4)
    __th_6 = cons([sym("add-r"), 20, 1, 3], __th_5)
    __th_7 = cons([sym("str-x"), 2, 31, 0], __th_6)
    __th_8 = cons([sym("ubfm"), 0, 0, 20, 63], __th_7)
    __th_9 = cons([sym("add-r"), 22, 2, 0], __th_8)
    __th_10 = cons([sym("sub-i"), 22, 22, 4], __th_9)
    __th_11 = cons([sym("ldr-x"), 23, 20, 0], __th_10)
    __th_12 = cons([sym("add-r"), 23, 23, 2], __th_11)
    __th_13 = cons([sym("ldr-x"), 24, 20, 8], __th_12)
    __th_14 = cons([sym("ldr-x"), 25, 20, 16], __th_13)
    __th_15 = cons([sym("sub-i"), 25, 25, 1], __th_14)
    __th_16 = cons([sym("ldr-x"), 26, 20, 24], __th_15)
    __th_17 = cons([sym("movn"), 1, 6, 0], __th_16)
    __th_18 = cons([sym("cmp-r"), 26, 1], __th_17)
    __th_19 = cons([sym("bcond"), "ge", ".Lr5ap_shi"], __th_18)
    __th_20 = cons([sym("movz"), 24, 0, 0], __th_19)
    __th_21 = cons([sym("b"), ".Lr5ap_shd"], __th_20)
    __th_22 = cons([sym("lbl"), ".Lr5ap_shi"], __th_21)
    __th_23 = cons([sym("movz"), 1, 56, 0], __th_22)
    __th_24 = cons([sym("sub-r"), 1, 1, 26], __th_23)
    __th_25 = cons([sym("lslv"), 24, 24, 1], __th_24)
    __th_26 = cons([sym("lbl"), ".Lr5ap_shd"], __th_25)
    __th_27 = cons([sym("str-x"), 23, 31, 24], __th_26)
    __th_28 = cons([sym("str-x"), 24, 31, 32], __th_27)
    __th_29 = cons([sym("str-x"), 25, 31, 40], __th_28)
    __th_30 = cons([sym("str-x"), 26, 31, 48], __th_29)
    __th_31 = cons([sym("ldr-x"), 27, 20, 32], __th_30)
    __th_32 = cons([sym("ldr-x"), 0, 20, 40], __th_31)
    __th_33 = cons([sym("str-x"), 0, 31, 8], __th_32)
    __th_34 = cons([sym("str-w"), 31, 31, 60], __th_33)
    __th_35 = cons([sym("str-x"), 31, 31, 16], __th_34)
    __th_36 = cons([sym("add-i"), 21, 19, 1456], __th_35)
    __th_37 = cons([sym("lbl"), ".Lr5ap_mlp"], __th_36)
    __th_38 = cons([sym("ldr-x"), 0, 31, 16], __th_37)
    __th_39 = cons([sym("ldr-x"), 1, 31, 8], __th_38)
    __th_40 = cons([sym("cmp-r"), 0, 1], __th_39)
    __th_41 = cons([sym("bcond"), "hs", ".Lr5ap_ok"], __th_40)
    __th_42 = cons([sym("add-i"), 6, 20, 984], __th_41)
    __th_43 = cons([sym("ldr-rw"), 7, 6, 0, 1], __th_42)
    __th_44 = cons([sym("str-w"), 7, 31, 56], __th_43)
    __th_45 = xa_r5a_vp8_refill(21, ".Lr5ap_eof", ".Lr5ap_rfa", __th_44)
    __th_46 = cons([sym("movz"), 2, 0, 0], __th_45)
    __th_47 = cons([sym("ubfm"), 0, 27, 0, 0], __th_46)
    __th_48 = cons([sym("cbz"), 0, ".Lr5ap_segd"], __th_47)
    __th_49 = cons([sym("ubfm"), 0, 27, 16, 23], __th_48)
    __th_50 = xa_r5a_vp8_bool_val(".Lr5ap_psg", __th_49)
    __th_51 = cons([sym("ubfm"), 0, 27, 24, 31], __th_50)
    __th_52 = cons([sym("ubfm"), 1, 27, 32, 39], __th_51)
    __th_53 = cons([sym("cmp-i"), 2, 0], __th_52)
    __th_54 = cons([sym("csel"), 0, 1, 0, "ne"], __th_53)
    __th_55 = cons([sym("mov-rr"), 8, 2], __th_54)
    __th_56 = xa_r5a_vp8_bool_val(".Lr5ap_psa", __th_55)
    __th_57 = cons([sym("add-r-lsl"), 2, 2, 8, 1], __th_56)
    __th_58 = cons([sym("lbl"), ".Lr5ap_segd"], __th_57)
    __th_59 = cons([sym("str-b"), 2, 21, 0], __th_58)
    __th_60 = cons([sym("movz"), 2, 0, 0], __th_59)
    __th_61 = cons([sym("ubfm"), 0, 27, 1, 1], __th_60)
    __th_62 = cons([sym("cbz"), 0, ".Lr5ap_skd"], __th_61)
    __th_63 = cons([sym("ubfm"), 0, 27, 8, 15], __th_62)
    __th_64 = xa_r5a_vp8_bool_val(".Lr5ap_psk", __th_63)
    __th_65 = cons([sym("lbl"), ".Lr5ap_skd"], __th_64)
    __th_66 = cons([sym("str-b"), 2, 21, 1], __th_65)
    __th_67 = xa_r5a_vp8_refill(21, ".Lr5ap_eof", ".Lr5ap_rfy", __th_66)
    __th_68 = cons([sym("movz"), 0, 145, 0], __th_67)
    __th_69 = xa_r5a_vp8_bit_j0(".Lr5ap_i4", ".Lr5ap_pym", __th_68)
    __th_70 = cons([sym("str-b"), 31, 21, 2], __th_69)
    __th_71 = cons([sym("movz"), 0, 156, 0], __th_70)
    __th_72 = xa_r5a_vp8_bool_val(".Lr5ap_pya", __th_71)
    __th_73 = cons([sym("movz"), 0, 163, 0], __th_72)
    __th_74 = cons([sym("movz"), 1, 128, 0], __th_73)
    __th_75 = cons([sym("cmp-i"), 2, 0], __th_74)
    __th_76 = cons([sym("csel"), 0, 1, 0, "ne"], __th_75)
    __th_77 = cons([sym("mov-rr"), 8, 2], __th_76)
    __th_78 = xa_r5a_vp8_bool_val(".Lr5ap_pyb", __th_77)
    __th_79 = cons([sym("cbnz"), 8, ".Lr5ap_ymb"], __th_78)
    __th_80 = cons([sym("add-r"), 2, 2, 2], __th_79)
    __th_81 = cons([sym("b"), ".Lr5ap_ymst"], __th_80)
    __th_82 = cons([sym("lbl"), ".Lr5ap_ymb"], __th_81)
    __th_83 = cons([sym("movz"), 0, 3, 0], __th_82)
    __th_84 = cons([sym("sub-r-lsl"), 2, 0, 2, 1], __th_83)
    __th_85 = cons([sym("lbl"), ".Lr5ap_ymst"], __th_84)
    __th_86 = cons([sym("str-b"), 2, 21, 4], __th_85)
    __th_87 = cons([sym("orr-r-lsl"), 2, 2, 2, 8], __th_86)
    __th_88 = cons([sym("orr-r-lsl"), 2, 2, 2, 16], __th_87)
    __th_89 = cons([sym("str-w"), 2, 31, 60], __th_88)
    __th_90 = cons([sym("b"), ".Lr5ap_uv"], __th_89)
    __th_91 = cons([sym("lbl"), ".Lr5ap_i4"], __th_90)
    __th_92 = cons([sym("movz"), 0, 1, 0], __th_91)
    __th_93 = cons([sym("str-b"), 0, 21, 2], __th_92)
    __th_94 = cons([sym("movz"), 8, 0, 0], __th_93)
    __th_95 = cons([sym("lbl"), ".Lr5ap_blp"], __th_94)
    __th_96 = cons([sym("cmp-i"), 8, 16], __th_95)
    __th_97 = cons([sym("bcond"), "hs", ".Lr5ap_uv"], __th_96)
    __th_98 = cons([sym("ubfm"), 0, 8, 0, 1], __th_97)
    __th_99 = cons([sym("add-i"), 6, 31, 56], __th_98)
    __th_100 = cons([sym("ldr-rb"), 7, 6, 0, 0], __th_99)
    __th_101 = cons([sym("cbnz"), 0, ".Lr5ap_lmok"], __th_100)
    __th_102 = cons([sym("ubfm"), 1, 8, 2, 3], __th_101)
    __th_103 = cons([sym("add-i"), 6, 31, 60], __th_102)
    __th_104 = cons([sym("ldr-rb"), 9, 6, 1, 0], __th_103)
    __th_105 = cons([sym("lbl"), ".Lr5ap_lmok"], __th_104)
    __th_106 = cons([sym("add-r-lsl"), 0, 7, 7, 2], __th_105)
    __th_107 = cons([sym("add-r"), 0, 0, 0], __th_106)
    __th_108 = cons([sym("add-r"), 0, 0, 9], __th_107)
    __th_109 = cons([sym("add-r-lsl"), 7, 0, 0, 3], __th_108)
    __th_110 = cons([sym("add-r"), 7, 7, 20], __th_109)
    __th_111 = cons([sym("add-i"), 7, 7, 64], __th_110)
    __th_112 = xa_r5a_vp8_refill(8, ".Lr5ap_eof", ".Lr5ap_rf0", __th_111)
    __th_113 = cons([sym("ldr-b"), 0, 7, 0], __th_112)
    __th_114 = xa_r5a_vp8_bit_j0(".Lr5ap_bmdc", ".Lr5ap_pb0", __th_113)
    __th_115 = cons([sym("movz"), 10, 1, 0], __th_114)
    __th_116 = cons([sym("lbl"), ".Lr5ap_tlp"], __th_115)
    __th_117 = xa_r5a_vp8_refill(8, ".Lr5ap_eof", ".Lr5ap_rfb", __th_116)
    __th_118 = cons([sym("ldr-rb"), 0, 7, 10, 0], __th_117)
    __th_119 = xa_r5a_vp8_bit_j0(".Lr5ap_bmz", ".Lr5ap_bmo", __th_118)
    __th_120 = cons([sym("add-i"), 6, 20, 965], __th_119)
    __th_121 = cons([sym("add-r-lsl"), 6, 6, 10, 1], __th_120)
    __th_122 = cons([sym("ldr-b"), 10, 6, 0], __th_121)
    __th_123 = cons([sym("b"), ".Lr5ap_bmg"], __th_122)
    __th_124 = cons([sym("lbl"), ".Lr5ap_bmz"], __th_123)
    __th_125 = cons([sym("add-i"), 6, 20, 964], __th_124)
    __th_126 = cons([sym("add-r-lsl"), 6, 6, 10, 1], __th_125)
    __th_127 = cons([sym("ldr-b"), 10, 6, 0], __th_126)
    __th_128 = cons([sym("lbl"), ".Lr5ap_bmg"], __th_127)
    __th_129 = cons([sym("sbfm"), 10, 10, 0, 7], __th_128)
    __th_130 = cons([sym("cmp-i"), 10, 0], __th_129)
    __th_131 = cons([sym("bcond"), "gt", ".Lr5ap_tlp"], __th_130)
    __th_132 = cons([sym("sub-r"), 9, 31, 10], __th_131)
    __th_133 = cons([sym("b"), ".Lr5ap_bmst"], __th_132)
    __th_134 = cons([sym("lbl"), ".Lr5ap_bmdc"], __th_133)
    __th_135 = cons([sym("movz"), 9, 0, 0], __th_134)
    __th_136 = cons([sym("lbl"), ".Lr5ap_bmst"], __th_135)
    __th_137 = cons([sym("add-i"), 6, 21, 4], __th_136)
    __th_138 = cons([sym("str-rb"), 9, 6, 8, 0], __th_137)
    __th_139 = cons([sym("ubfm"), 0, 8, 0, 1], __th_138)
    __th_140 = cons([sym("add-i"), 6, 31, 56], __th_139)
    __th_141 = cons([sym("str-rb"), 9, 6, 0, 0], __th_140)
    __th_142 = cons([sym("cmp-i"), 0, 3], __th_141)
    __th_143 = cons([sym("bcond"), "ne", ".Lr5ap_bnx"], __th_142)
    __th_144 = cons([sym("ubfm"), 1, 8, 2, 3], __th_143)
    __th_145 = cons([sym("add-i"), 6, 31, 60], __th_144)
    __th_146 = cons([sym("str-rb"), 9, 6, 1, 0], __th_145)
    __th_147 = cons([sym("lbl"), ".Lr5ap_bnx"], __th_146)
    __th_148 = cons([sym("add-i"), 8, 8, 1], __th_147)
    __th_149 = cons([sym("b"), ".Lr5ap_blp"], __th_148)
    __th_150 = cons([sym("lbl"), ".Lr5ap_uv"], __th_149)
    __th_151 = xa_r5a_vp8_refill(21, ".Lr5ap_eof", ".Lr5ap_rfc", __th_150)
    __th_152 = cons([sym("movz"), 0, 142, 0], __th_151)
    __th_153 = xa_r5a_vp8_bool_val(".Lr5ap_pua", __th_152)
    __th_154 = cons([sym("cbz"), 2, ".Lr5ap_uvst"], __th_153)
    __th_155 = cons([sym("movz"), 0, 114, 0], __th_154)
    __th_156 = xa_r5a_vp8_bool_val(".Lr5ap_pub", __th_155)
    __th_157 = cons([sym("cbnz"), 2, ".Lr5ap_uvh"], __th_156)
    __th_158 = cons([sym("movz"), 2, 2, 0], __th_157)
    __th_159 = cons([sym("b"), ".Lr5ap_uvst"], __th_158)
    __th_160 = cons([sym("lbl"), ".Lr5ap_uvh"], __th_159)
    __th_161 = cons([sym("movz"), 0, 183, 0], __th_160)
    __th_162 = xa_r5a_vp8_bool_val(".Lr5ap_puc", __th_161)
    __th_163 = cons([sym("movz"), 0, 3, 0], __th_162)
    __th_164 = cons([sym("sub-r-lsl"), 2, 0, 2, 1], __th_163)
    __th_165 = cons([sym("lbl"), ".Lr5ap_uvst"], __th_164)
    __th_166 = cons([sym("str-b"), 2, 21, 3], __th_165)
    __th_167 = cons([sym("add-i"), 21, 21, 20], __th_166)
    __th_168 = cons([sym("ldr-x"), 0, 31, 16], __th_167)
    __th_169 = cons([sym("add-i"), 0, 0, 1], __th_168)
    __th_170 = cons([sym("str-x"), 0, 31, 16], __th_169)
    __th_171 = cons([sym("b"), ".Lr5ap_mlp"], __th_170)
    __th_172 = cons([sym("lbl"), ".Lr5ap_eof"], __th_171)
    __th_173 = cons([sym("ldr-x"), 23, 31, 24], __th_172)
    __th_174 = cons([sym("ldr-x"), 24, 31, 32], __th_173)
    __th_175 = cons([sym("ldr-x"), 25, 31, 40], __th_174)
    __th_176 = cons([sym("ldr-x"), 26, 31, 48], __th_175)
    __th_177 = cons([sym("movz"), 7, 2, 0], __th_176)
    __th_178 = cons([sym("b"), ".Lr5ap_fin"], __th_177)
    __th_179 = cons([sym("lbl"), ".Lr5ap_ok"], __th_178)
    __th_180 = cons([sym("movz"), 0, 0, 0], __th_179)
    __th_181 = cons([sym("ldr-x"), 1, 31, 8], __th_180)
    __th_182 = cons([sym("add-i"), 6, 19, 1456], __th_181)
    __th_183 = cons([sym("add-i"), 8, 20, 984], __th_182)
    __th_184 = cons([sym("lbl"), ".Lr5ap_cmtlp"], __th_183)
    __th_185 = cons([sym("cmp-r"), 0, 1], __th_184)
    __th_186 = cons([sym("bcond"), "hs", ".Lr5ap_cmtdn"], __th_185)
    __th_187 = cons([sym("ldr-b"), 2, 6, 2], __th_186)
    __th_188 = cons([sym("cbnz"), 2, ".Lr5ap_cmti"], __th_187)
    __th_189 = cons([sym("ldr-b"), 2, 6, 4], __th_188)
    __th_190 = cons([sym("orr-r-lsl"), 2, 2, 2, 8], __th_189)
    __th_191 = cons([sym("orr-r-lsl"), 2, 2, 2, 16], __th_190)
    __th_192 = cons([sym("b"), ".Lr5ap_cmtst"], __th_191)
    __th_193 = cons([sym("lbl"), ".Lr5ap_cmti"], __th_192)
    __th_194 = cons([sym("ldr-w"), 2, 6, 16], __th_193)
    __th_195 = cons([sym("lbl"), ".Lr5ap_cmtst"], __th_194)
    __th_196 = cons([sym("str-w"), 2, 8, 0], __th_195)
    __th_197 = cons([sym("add-i"), 6, 6, 20], __th_196)
    __th_198 = cons([sym("add-i"), 8, 8, 4], __th_197)
    __th_199 = cons([sym("add-i"), 0, 0, 1], __th_198)
    __th_200 = cons([sym("b"), ".Lr5ap_cmtlp"], __th_199)
    __th_201 = cons([sym("lbl"), ".Lr5ap_cmtdn"], __th_200)
    __th_202 = cons([sym("movz"), 7, 1, 0], __th_201)
    __th_203 = cons([sym("lbl"), ".Lr5ap_fin"], __th_202)
    __th_204 = cons([sym("movn"), 1, 6, 0], __th_203)
    __th_205 = cons([sym("cmp-r"), 26, 1], __th_204)
    __th_206 = cons([sym("bcond"), "ge", ".Lr5ap_sho"], __th_205)
    __th_207 = cons([sym("movz"), 24, 0, 0], __th_206)
    __th_208 = cons([sym("b"), ".Lr5ap_shod"], __th_207)
    __th_209 = cons([sym("lbl"), ".Lr5ap_sho"], __th_208)
    __th_210 = cons([sym("movz"), 1, 56, 0], __th_209)
    __th_211 = cons([sym("sub-r"), 1, 1, 26], __th_210)
    __th_212 = cons([sym("lsrv"), 24, 24, 1], __th_211)
    __th_213 = cons([sym("lbl"), ".Lr5ap_shod"], __th_212)
    __th_214 = cons([sym("ldr-x"), 2, 31, 0], __th_213)
    __th_215 = cons([sym("sub-r"), 23, 23, 2], __th_214)
    __th_216 = cons([sym("add-i"), 25, 25, 1], __th_215)
    __th_217 = cons([sym("str-x"), 23, 20, 0], __th_216)
    __th_218 = cons([sym("str-x"), 24, 20, 8], __th_217)
    __th_219 = cons([sym("str-x"), 25, 20, 16], __th_218)
    __th_220 = cons([sym("str-x"), 26, 20, 24], __th_219)
    __th_221 = cons([sym("str-x"), 7, 20, 56], __th_220)
    __th_222 = xa_r5a_lpf16_sp_regs(sym("ldr-x"), 19, 27, 64, __th_221)
    __th_223 = cons([sym("add-i"), 31, 31, 144], __th_222)
    __th_224 = cons([sym("movz"), 0, 1, 0], __th_223)
    return cons([sym("b"), ".Lr5l_exit"], __th_224)

# Helper: apply signed saturating delta d (v20) to u8 vector reg r (via XOR 0x80 with hoisted v29): add when add-p, else sub.
# local
def xa_r5a_lpf16_apply(r, d, add_p, acc):
    __th_1 = acc
    __th_2 = cons([sym("v-eor"), sym("b16"), r, r, 29], __th_1)
    __th_3 = cons(xa_r4a_r3((1310723072 if al_truthy(add_p) else 1310731264), r, r, d), __th_2)
    return cons([sym("v-eor"), sym("b16"), r, r, 29], __th_3)

# Helper: compute MB filter delta v20 = sqxtn/2(sshr.8h(a_nh_lo/hi (v18/v19) * fac + 63 (v21), 7)).
# local
def xa_r5a_lpf16_mb_delta(fac, acc):
    __th_1 = acc
    __th_2 = cons([sym("movz"), 14, fac, 0], __th_1)
    __th_3 = cons(xa_r4a_r2(1308756992, 28, 14), __th_2)
    __th_4 = cons(xa_r4a_r3(1314954240, 20, 18, 28), __th_3)
    __th_5 = cons(xa_r4a_r3(1314954240, 28, 19, 28), __th_4)
    __th_6 = cons([sym("v-add"), sym("h8"), 20, 20, 21], __th_5)
    __th_7 = cons([sym("v-add"), sym("h8"), 28, 28, 21], __th_6)
    __th_8 = cons(xa_r4a_r2(1327039488, 20, 20), __th_7)
    __th_9 = cons(xa_r4a_r2(1327039488, 28, 28), __th_8)
    __th_10 = cons(xa_r4a_r2(237062144, 20, 20), __th_9)
    return cons(xa_r4a_r2(1310803968, 20, 28), __th_10)

# Helper: emit all 3 dual-8x8 transpose stages of `.Lr5alp_tr16` (st=0: 8b, st=1: 16b, st=2: 32b+vmov) with zero quoted data.
# local
def xa_r5a_tr16_emit(st, k, acc):
    if (st >= 3):
        return acc
    elif (k >= 4):
        return xa_r5a_tr16_emit((st + 1), 0, acc)
    elif al_num_eq(st, 0):
        s = (k * 2)
        return xa_r5a_tr16_emit(0, (k + 1), cons(
            xa_r4a_r3(1308649472, (17 + s), s, (s + 1)),
            cons(xa_r4a_r3(1308633088, (16 + s), s, (s + 1)), acc)
        ))
    elif al_num_eq(st, 1):
        d0 = ((al_div(k, 2) * 4) + (k % 2))
        s0 = (16 + d0)
        return xa_r5a_tr16_emit(1, (k + 1), cons(
            xa_r4a_r3(1312843776, (d0 + 2), s0, (s0 + 2)),
            cons(xa_r4a_r3(1312827392, d0, s0, (s0 + 2)), acc)
        ))
    else:
        return xa_r5a_tr16_emit(2, (k + 1), cons(
            [sym("v-mov"), k, (k + 16)],
            cons(
                xa_r4a_r3(1317038080, (k + 4), k, (k + 4)),
                cons(xa_r4a_r3(1317021696, (k + 16), k, (k + 4)), acc)
            )
        ))

# Helper: emit vertical LPF write-back loop body (shift sh, store op1 + optional str-h, for [x7] & [x11]) + step.
# local
def xa_r5a_lpf16_v_loop(lbl, sh, op1, h4_p, ret_p, acc):
    a1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (lambda __th_3: cons([op1, 0, 7, 0], __th_3))(cons([sym("ubfm"), 0, 0, sh, 63], __th_2))
            )(cons([sym("ldr-x"), 0, 9, 0], __th_1))
    )(cons([sym("lbl"), lbl], acc))
    a2 = (
        cons([sym("str-h"), 0, 7, 4], cons([sym("ubfm"), 0, 0, 32, 63], a1))
        if al_truthy(h4_p)
        else a1
    )
    a3 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (lambda __th_3: cons([op1, 0, 11, 0], __th_3))(cons([sym("ubfm"), 0, 0, sh, 63], __th_2))
            )(cons([sym("ldr-x"), 0, 9, 64], __th_1))
    )(a2)
    a4 = (
        cons([sym("str-h"), 0, 11, 4], cons([sym("ubfm"), 0, 0, 32, 63], a3))
        if al_truthy(h4_p)
        else a3
    )
    a5 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (lambda __th_5: cons([sym("cbnz"), 4, lbl], __th_5))(cons([sym("sub-i"), 4, 4, 1], __th_4))
                            )(cons([sym("add-r"), 11, 11, 20], __th_3))
                    )(cons([sym("add-r"), 7, 7, 20], __th_2))
            )(cons([sym("add-i"), 9, 9, 8], __th_1))
    )(a4)
    if al_truthy(ret_p):
        return cons([sym("b"), ".Lr5alp_vret"], a5)
    else:
        return a5

# Emit shared full-16-wide NEON LPF core `.Lr5alp_core` + dual-8x8 16B transpose `.Lr5alp_tr16`.
# Core inputs: v0..v7 (16 lanes p3..q3), v29=dup(128), x5=lim, x6=thresh2, x8=hev, x10=is_mb.
# Core outputs: x14=fmask_any (0 => unmodified), x12=nonhev_any (0 => all-HEV p0/q0 only), v1..v6 updated in-place.
# local
def xa_r5a_lpf16_core_and_tr(acc):
    __th_1 = acc
    __th_2 = cons([sym("lbl"), ".Lr5alp_core"], __th_1)
    __th_3 = cons(xa_r4a_r3(1847620608, 16, 2, 3), __th_2)
    __th_4 = cons(xa_r4a_r3(1847620608, 17, 4, 5), __th_3)
    __th_5 = cons(xa_r4a_r3(1847616512, 18, 16, 17), __th_4)
    __th_6 = cons(xa_r4a_r2(1308691456, 28, 8), __th_5)
    __th_7 = cons(xa_r4a_r3(1847604224, 24, 18, 28), __th_6)
    __th_8 = cons(xa_r4a_r3(1847620608, 16, 1, 2), __th_7)
    __th_9 = cons(xa_r4a_r3(1847616512, 18, 18, 16), __th_8)
    __th_10 = cons(xa_r4a_r3(1847620608, 16, 5, 6), __th_9)
    __th_11 = cons(xa_r4a_r3(1847616512, 18, 18, 16), __th_10)
    __th_12 = cons(xa_r4a_r3(1847620608, 16, 0, 1), __th_11)
    __th_13 = cons(xa_r4a_r3(1847616512, 18, 18, 16), __th_12)
    __th_14 = cons(xa_r4a_r3(1847620608, 16, 6, 7), __th_13)
    __th_15 = cons(xa_r4a_r3(1847616512, 18, 18, 16), __th_14)
    __th_16 = cons(xa_r4a_r2(1308691456, 28, 5), __th_15)
    __th_17 = cons(xa_r4a_r3(1847606272, 25, 28, 18), __th_16)
    __th_18 = cons(xa_r4a_r3(1847620608, 16, 3, 4), __th_17)
    __th_19 = cons(xa_r4a_r3(1847620608, 17, 2, 5), __th_18)
    __th_20 = cons([sym("add-i"), 14, 6, 1], __th_19)
    __th_21 = cons(xa_r4a_r2(1308756992, 28, 14), __th_20)
    __th_22 = cons(xa_r4a_r2(789095424, 18, 16), __th_21)
    __th_23 = cons(xa_r4a_r2(789095424, 19, 17), __th_22)
    __th_24 = cons(xa_r4a_r2(1326601216, 18, 18), __th_23)
    __th_25 = cons([sym("v-add"), sym("h8"), 18, 18, 19], __th_24)
    __th_26 = cons(xa_r4a_r3(1314927616, 20, 28, 18), __th_25)
    __th_27 = cons(xa_r4a_r2(1862837248, 18, 16), __th_26)
    __th_28 = cons(xa_r4a_r2(1862837248, 19, 17), __th_27)
    __th_29 = cons(xa_r4a_r2(1326601216, 18, 18), __th_28)
    __th_30 = cons([sym("v-add"), sym("h8"), 18, 18, 19], __th_29)
    __th_31 = cons(xa_r4a_r3(1314927616, 21, 28, 18), __th_30)
    __th_32 = cons(xa_r4a_r2(237062144, 26, 20), __th_31)
    __th_33 = cons(xa_r4a_r2(1310803968, 26, 21), __th_32)
    __th_34 = cons([sym("v-and"), sym("b16"), 25, 25, 26], __th_33)
    __th_35 = cons(xa_r4a_r2(1848682496, 28, 25), __th_34)
    __th_36 = cons([sym("v-umov-s"), 14, 28, 0], __th_35)
    __th_37 = cons([sym("cbz"), 14, ".Lr5alp_cret"], __th_36)
    __th_38 = cons(xa_r4a_r3(1314921472, 26, 25, 24), __th_37)
    __th_39 = cons(xa_r4a_r2(1848682496, 28, 26), __th_38)
    __th_40 = cons([sym("v-umov-s"), 12, 28, 0], __th_39)
    __th_41 = cons([sym("v-eor"), sym("b16"), 18, 2, 29], __th_40)
    __th_42 = cons([sym("v-eor"), sym("b16"), 19, 5, 29], __th_41)
    __th_43 = cons(xa_r4a_r3(1310731264, 20, 18, 19), __th_42)
    __th_44 = cons(xa_r4a_r2(252224512, 18, 20), __th_43)
    __th_45 = cons(xa_r4a_r2(1325966336, 19, 20), __th_44)
    __th_46 = cons([sym("movz"), 14, 3, 0], __th_45)
    __th_47 = cons(xa_r4a_r2(1308756992, 28, 14), __th_46)
    __th_48 = cons(xa_r4a_r2(789095424, 16, 4), __th_47)
    __th_49 = cons(xa_r4a_r2(789095424, 20, 3), __th_48)
    __th_50 = cons([sym("v-sub"), sym("h8"), 16, 16, 20], __th_49)
    __th_51 = cons(xa_r4a_r3(1314954240, 16, 16, 28), __th_50)
    __th_52 = cons(xa_r4a_r2(1862837248, 17, 4), __th_51)
    __th_53 = cons(xa_r4a_r2(1862837248, 20, 3), __th_52)
    __th_54 = cons([sym("v-sub"), sym("h8"), 17, 17, 20], __th_53)
    __th_55 = cons(xa_r4a_r3(1314954240, 17, 17, 28), __th_54)
    __th_56 = cons([sym("v-add"), sym("h8"), 18, 18, 16], __th_55)
    __th_57 = cons([sym("v-add"), sym("h8"), 19, 19, 17], __th_56)
    __th_58 = cons(xa_r4a_r2(237062144, 27, 18), __th_57)
    __th_59 = cons(xa_r4a_r2(1310803968, 27, 19), __th_58)
    __th_60 = cons([sym("v-and"), sym("b16"), 27, 27, 25], __th_59)
    __th_61 = cons([sym("movz"), 14, 4, 0], __th_60)
    __th_62 = cons(xa_r4a_r2(1308691456, 28, 14), __th_61)
    __th_63 = cons(xa_r4a_r3(1310723072, 22, 27, 28), __th_62)
    __th_64 = cons(xa_r4a_r2(1326253056, 22, 22), __th_63)
    __th_65 = cons([sym("movz"), 14, 3, 0], __th_64)
    __th_66 = cons(xa_r4a_r2(1308691456, 28, 14), __th_65)
    __th_67 = cons(xa_r4a_r3(1310723072, 23, 27, 28), __th_66)
    __th_68 = cons(xa_r4a_r2(1326253056, 23, 23), __th_67)
    __th_69 = cons([sym("cbz"), 10, ".Lr5alp_cin"], __th_68)
    __th_70 = cons(xa_r4a_r3(1314921472, 26, 27, 24), __th_69)
    __th_71 = cons(xa_r4a_r2(252224512, 18, 26), __th_70)
    __th_72 = cons(xa_r4a_r2(1325966336, 19, 26), __th_71)
    __th_73 = cons([sym("movz"), 14, 63, 0], __th_72)
    __th_74 = cons(xa_r4a_r2(1308756992, 21, 14), __th_73)
    __th_75 = xa_r5a_lpf16_mb_delta(27, __th_74)
    __th_76 = cons([sym("v-mov"), 28, 24], __th_75)
    __th_77 = cons([sym("v-bsl"), sym("b16"), 28, 23, 20], __th_76)
    __th_78 = xa_r5a_lpf16_apply(3, 28, True, __th_77)
    __th_79 = cons([sym("v-mov"), 28, 24], __th_78)
    __th_80 = cons([sym("v-bsl"), sym("b16"), 28, 22, 20], __th_79)
    __th_81 = xa_r5a_lpf16_apply(4, 28, None, __th_80)
    __th_82 = cons([sym("cbz"), 12, ".Lr5alp_cnz"], __th_81)
    __th_83 = xa_r5a_lpf16_mb_delta(18, __th_82)
    __th_84 = xa_r5a_lpf16_apply(2, 20, True, __th_83)
    __th_85 = xa_r5a_lpf16_apply(5, 20, None, __th_84)
    __th_86 = xa_r5a_lpf16_mb_delta(9, __th_85)
    __th_87 = xa_r5a_lpf16_apply(1, 20, True, __th_86)
    __th_88 = xa_r5a_lpf16_apply(6, 20, None, __th_87)
    __th_89 = cons([sym("lbl"), ".Lr5alp_cnz"], __th_88)
    __th_90 = cons([sym("movz"), 14, 1, 0], __th_89)
    __th_91 = cons([sym("lbl"), ".Lr5alp_cret"], __th_90)
    __th_92 = cons([sym("ret")], __th_91)
    __th_93 = cons([sym("lbl"), ".Lr5alp_cin"], __th_92)
    __th_94 = cons(xa_r4a_r2(237062144, 27, 16), __th_93)
    __th_95 = cons(xa_r4a_r2(1310803968, 27, 17), __th_94)
    __th_96 = cons([sym("v-and"), sym("b16"), 27, 27, 26], __th_95)
    __th_97 = cons([sym("movz"), 14, 4, 0], __th_96)
    __th_98 = cons(xa_r4a_r2(1308691456, 28, 14), __th_97)
    __th_99 = cons(xa_r4a_r3(1310723072, 20, 27, 28), __th_98)
    __th_100 = cons(xa_r4a_r2(1326253056, 20, 20), __th_99)
    __th_101 = cons([sym("movz"), 14, 3, 0], __th_100)
    __th_102 = cons(xa_r4a_r2(1308691456, 28, 14), __th_101)
    __th_103 = cons(xa_r4a_r3(1310723072, 21, 27, 28), __th_102)
    __th_104 = cons(xa_r4a_r2(1326253056, 21, 21), __th_103)
    __th_105 = cons([sym("v-mov"), 28, 24], __th_104)
    __th_106 = cons([sym("v-bsl"), sym("b16"), 28, 23, 21], __th_105)
    __th_107 = xa_r5a_lpf16_apply(3, 28, True, __th_106)
    __th_108 = cons([sym("v-mov"), 28, 24], __th_107)
    __th_109 = cons([sym("v-bsl"), sym("b16"), 28, 22, 20], __th_108)
    __th_110 = xa_r5a_lpf16_apply(4, 28, None, __th_109)
    __th_111 = cons([sym("cbz"), 12, ".Lr5alp_cnz"], __th_110)
    __th_112 = cons([sym("movz"), 14, 1, 0], __th_111)
    __th_113 = cons(xa_r4a_r2(1308756992, 28, 14), __th_112)
    __th_114 = cons(xa_r4a_r2(252224512, 18, 20), __th_113)
    __th_115 = cons(xa_r4a_r2(1325966336, 19, 20), __th_114)
    __th_116 = cons([sym("v-add"), sym("h8"), 18, 18, 28], __th_115)
    __th_117 = cons([sym("v-add"), sym("h8"), 19, 19, 28], __th_116)
    __th_118 = cons(xa_r4a_r2(1327432704, 18, 18), __th_117)
    __th_119 = cons(xa_r4a_r2(1327432704, 19, 19), __th_118)
    __th_120 = cons(xa_r4a_r2(237062144, 20, 18), __th_119)
    __th_121 = cons(xa_r4a_r2(1310803968, 20, 19), __th_120)
    __th_122 = xa_r5a_lpf16_apply(2, 20, True, __th_121)
    __th_123 = xa_r5a_lpf16_apply(5, 20, None, __th_122)
    __th_124 = cons([sym("b"), ".Lr5alp_cnz"], __th_123)
    __th_125 = cons([sym("lbl"), ".Lr5alp_tr16"], __th_124)
    __th_126 = xa_r5a_tr16_emit(0, 0, __th_125)
    return cons([sym("ret")], __th_126)

# Helper: load (ld-p=t) or store (ld-p=nil) `n` paired 8B rows v[r0..r0+n-1] at [x7]/[x11], advancing by x20.
# local
def xa_r5a_lpf16_pair(ld_p, r0, n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_r5a_lpf16_pair(ld_p, (r0 + 1), (n - 1), (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        cons([sym("add-r"), 11, 11, 20], __th_4)
                                )(cons([sym("add-r"), 7, 7, 20], __th_3))
                        )(cons(xa_r4a_r2((1296073728 if al_truthy(ld_p) else 1291879424), r0, 11), __th_2))
                )(cons([(sym("ldr-d") if al_truthy(ld_p) else sym("str-d")), r0, 7, 0], __th_1))
        )(acc))

# Helper: spill v0..v7 low 64b to [sp+0..63] and high 64b to [sp+64..127] (aligned 8B stores -> 0-cycle STLF!).
# local
def xa_r5a_lpf16_spill_v8(r, acc):
    if (r >= 8):
        return acc
    else:
        return xa_r5a_lpf16_spill_v8((r + 1), (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                cons([sym("add-i"), 9, 9, 8], __th_3)
                        )(cons(xa_r4a_r2(1291879424, r, 9), __th_2))
                )(cons([sym("str-d"), r, 31, (r * 8)], __th_1))
        )(acc))

# Emit shared 16-wide Vertical LPF helper `.Lr5alp_v16` (handles BOTH 16-row Y AND paired 8-row U+V!).
# Inputs: x1=p_lo, x20=st, x27=v_off (8*st for Y, 24*st for U+V), x5=lim, x6=thresh2, x8=hev, x10=is_mb.
# local
def xa_r5a_lpf16_v_sub(acc):
    __th_1 = acc
    __th_2 = cons([sym("lbl"), ".Lr5alp_v16"], __th_1)
    __th_3 = cons([sym("mov-rr"), 15, 30], __th_2)
    __th_4 = cons([sym("sub-i"), 7, 1, 4], __th_3)
    __th_5 = cons([sym("add-r"), 11, 7, 27], __th_4)
    __th_6 = xa_r5a_lpf16_pair(True, 0, 8, __th_5)
    __th_7 = cons([sym("bl"), ".Lr5alp_tr16"], __th_6)
    __th_8 = cons([sym("bl"), ".Lr5alp_core"], __th_7)
    __th_9 = cons([sym("cbz"), 14, ".Lr5alp_vret"], __th_8)
    __th_10 = cons([sym("bl"), ".Lr5alp_tr16"], __th_9)
    __th_11 = cons([sym("add-i"), 9, 31, 64], __th_10)
    __th_12 = xa_r5a_lpf16_spill_v8(0, __th_11)
    __th_13 = cons([sym("mov-rr"), 7, 1], __th_12)
    __th_14 = cons([sym("add-r"), 11, 1, 27], __th_13)
    __th_15 = cons([sym("mov-rr"), 9, 31], __th_14)
    __th_16 = cons([sym("movz"), 4, 8, 0], __th_15)
    __th_17 = cons([sym("cbz"), 12, ".Lr5alp_vhev"], __th_16)
    __th_18 = cons([sym("cbz"), 10, ".Lr5alp_vin"], __th_17)
    __th_19 = cons([sym("sub-i"), 7, 7, 3], __th_18)
    __th_20 = cons([sym("sub-i"), 11, 11, 3], __th_19)
    __th_21 = xa_r5a_lpf16_v_loop(".Lr5alp_vmblp", 8, sym("str-w"), True, True, __th_20)
    __th_22 = cons([sym("lbl"), ".Lr5alp_vin"], __th_21)
    __th_23 = cons([sym("sub-i"), 7, 7, 2], __th_22)
    __th_24 = cons([sym("sub-i"), 11, 11, 2], __th_23)
    __th_25 = xa_r5a_lpf16_v_loop(".Lr5alp_vinlp", 16, sym("str-w"), None, True, __th_24)
    __th_26 = cons([sym("lbl"), ".Lr5alp_vhev"], __th_25)
    __th_27 = cons([sym("sub-i"), 7, 7, 1], __th_26)
    __th_28 = cons([sym("sub-i"), 11, 11, 1], __th_27)
    __th_29 = xa_r5a_lpf16_v_loop(".Lr5alp_vhlp", 24, sym("str-h"), None, None, __th_28)
    __th_30 = cons([sym("lbl"), ".Lr5alp_vret"], __th_29)
    __th_31 = cons([sym("mov-rr"), 30, 15], __th_30)
    return cons([sym("ret")], __th_31)

# Helper: load/store `n` 16B Q rows at [x7] (op='ldr-q/'str-q), or shift v4..v7 -> v0..v3 when op='v-mov.
# local
def xa_r5a_lpf16_q_rows(op, r0, n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_r5a_lpf16_q_rows(op, (r0 + 1), (n - 1), (cons([sym("v-mov"), r0, (r0 + 4)], acc) if al_eq(op, sym("v-mov")) else (cons([op, r0, 7, 0], acc) if al_num_eq(n, 1) else cons([sym("add-r"), 7, 7, 20], cons([op, r0, 7, 0], acc)))))

# Emit zero-reload 4-edge Horizontal Y LPF + 2-edge Paired U+V Horizontal LPF inside `.Lr5a_vp8_lpfp`.
# local
def xa_r5a_lpf16_h_edges(acc):
    __th_1 = acc
    __th_2 = cons([sym("lbl"), ".Lr5alp_hy"], __th_1)
    __th_3 = cons([sym("ldr-x"), 1, 31, 152], __th_2)
    __th_4 = cons([sym("ldr-x"), 6, 31, 128], __th_3)
    __th_5 = cons([sym("orr-r"), 6, 6, 25], __th_4)
    __th_6 = cons([sym("cbz"), 6, ".Lr5alp_hy_nomb"], __th_5)
    __th_7 = cons([sym("sub-r-lsl"), 7, 1, 20, 2], __th_6)
    __th_8 = xa_r5a_lpf16_q_rows(sym("ldr-q"), 0, 8, __th_7)
    __th_9 = cons([sym("ubfm"), 6, 16, 16, 31], __th_8)
    __th_10 = cons([sym("movz"), 10, 1, 0], __th_9)
    __th_11 = cons([sym("bl"), ".Lr5alp_core"], __th_10)
    __th_12 = cons([sym("cbz"), 14, ".Lr5alp_hy_mbsk"], __th_11)
    __th_13 = cons([sym("sub-r-lsl"), 7, 1, 20, 2], __th_12)
    __th_14 = cons([sym("add-r"), 7, 7, 20], __th_13)
    __th_15 = cons([sym("cbz"), 12, ".Lr5alp_hy_mbh"], __th_14)
    __th_16 = xa_r5a_lpf16_q_rows(sym("str-q"), 1, 6, __th_15)
    __th_17 = cons([sym("b"), ".Lr5alp_hy_mbsk"], __th_16)
    __th_18 = cons([sym("lbl"), ".Lr5alp_hy_mbh"], __th_17)
    __th_19 = cons([sym("add-r"), 7, 7, 20], __th_18)
    __th_20 = cons([sym("add-r"), 7, 7, 20], __th_19)
    __th_21 = xa_r5a_lpf16_q_rows(sym("str-q"), 3, 2, __th_20)
    __th_22 = cons([sym("lbl"), ".Lr5alp_hy_mbsk"], __th_21)
    __th_23 = cons([sym("cbnz"), 17, ".Lr5alp_xnx"], __th_22)
    __th_24 = xa_r5a_lpf16_q_rows(sym("v-mov"), 0, 4, __th_23)
    __th_25 = cons([sym("b"), ".Lr5alp_hy_in"], __th_24)
    __th_26 = cons([sym("lbl"), ".Lr5alp_hy_nomb"], __th_25)
    __th_27 = cons([sym("cbnz"), 17, ".Lr5alp_xnx"], __th_26)
    __th_28 = cons([sym("mov-rr"), 7, 1], __th_27)
    __th_29 = xa_r5a_lpf16_q_rows(sym("ldr-q"), 0, 4, __th_28)
    __th_30 = cons([sym("lbl"), ".Lr5alp_hy_in"], __th_29)
    __th_31 = cons([sym("add-r-lsl"), 11, 1, 20, 2], __th_30)
    __th_32 = cons([sym("movz"), 9, 3, 0], __th_31)
    __th_33 = cons([sym("ubfm"), 6, 16, 0, 15], __th_32)
    __th_34 = cons([sym("movz"), 10, 0, 0], __th_33)
    __th_35 = cons([sym("lbl"), ".Lr5alp_hy_ilp"], __th_34)
    __th_36 = cons([sym("mov-rr"), 7, 11], __th_35)
    __th_37 = xa_r5a_lpf16_q_rows(sym("ldr-q"), 4, 4, __th_36)
    __th_38 = cons([sym("bl"), ".Lr5alp_core"], __th_37)
    __th_39 = cons([sym("cbz"), 14, ".Lr5alp_hy_istd"], __th_38)
    __th_40 = cons([sym("sub-r-lsl"), 7, 11, 20, 1], __th_39)
    __th_41 = cons([sym("cbz"), 12, ".Lr5alp_hy_ih"], __th_40)
    __th_42 = xa_r5a_lpf16_q_rows(sym("str-q"), 2, 4, __th_41)
    __th_43 = cons([sym("b"), ".Lr5alp_hy_istd"], __th_42)
    __th_44 = cons([sym("lbl"), ".Lr5alp_hy_ih"], __th_43)
    __th_45 = cons([sym("add-r"), 7, 7, 20], __th_44)
    __th_46 = xa_r5a_lpf16_q_rows(sym("str-q"), 3, 2, __th_45)
    __th_47 = cons([sym("lbl"), ".Lr5alp_hy_istd"], __th_46)
    __th_48 = cons([sym("sub-i"), 9, 9, 1], __th_47)
    __th_49 = cons([sym("cbz"), 9, ".Lr5alp_xnx"], __th_48)
    __th_50 = xa_r5a_lpf16_q_rows(sym("v-mov"), 0, 4, __th_49)
    __th_51 = cons([sym("add-r-lsl"), 11, 11, 20, 2], __th_50)
    __th_52 = cons([sym("b"), ".Lr5alp_hy_ilp"], __th_51)
    __th_53 = cons([sym("lbl"), ".Lr5alp_huv"], __th_52)
    __th_54 = cons([sym("ldr-x"), 1, 31, 152], __th_53)
    __th_55 = cons([sym("ldr-x"), 6, 31, 128], __th_54)
    __th_56 = cons([sym("orr-r"), 6, 6, 25], __th_55)
    __th_57 = cons([sym("cbz"), 6, ".Lr5alp_huv_nomb"], __th_56)
    __th_58 = cons([sym("sub-r-lsl"), 7, 1, 20, 2], __th_57)
    __th_59 = cons([sym("add-r"), 11, 7, 27], __th_58)
    __th_60 = xa_r5a_lpf16_pair(True, 0, 8, __th_59)
    __th_61 = cons([sym("ubfm"), 6, 16, 16, 31], __th_60)
    __th_62 = cons([sym("movz"), 10, 1, 0], __th_61)
    __th_63 = cons([sym("bl"), ".Lr5alp_core"], __th_62)
    __th_64 = cons([sym("cbz"), 14, ".Lr5alp_huv_mbsk"], __th_63)
    __th_65 = cons([sym("sub-r-lsl"), 7, 1, 20, 2], __th_64)
    __th_66 = cons([sym("add-r"), 7, 7, 20], __th_65)
    __th_67 = cons([sym("add-r"), 11, 7, 27], __th_66)
    __th_68 = cons([sym("cbz"), 12, ".Lr5alp_huv_mbh"], __th_67)
    __th_69 = xa_r5a_lpf16_pair(None, 1, 6, __th_68)
    __th_70 = cons([sym("b"), ".Lr5alp_huv_mbsk"], __th_69)
    __th_71 = cons([sym("lbl"), ".Lr5alp_huv_mbh"], __th_70)
    __th_72 = cons([sym("add-r-lsl"), 7, 7, 20, 1], __th_71)
    __th_73 = cons([sym("add-r-lsl"), 11, 11, 20, 1], __th_72)
    __th_74 = xa_r5a_lpf16_pair(None, 3, 2, __th_73)
    __th_75 = cons([sym("lbl"), ".Lr5alp_huv_mbsk"], __th_74)
    __th_76 = cons([sym("cbnz"), 17, ".Lr5alp_xnx"], __th_75)
    __th_77 = xa_r5a_lpf16_q_rows(sym("v-mov"), 0, 4, __th_76)
    __th_78 = cons([sym("b"), ".Lr5alp_huv_in"], __th_77)
    __th_79 = cons([sym("lbl"), ".Lr5alp_huv_nomb"], __th_78)
    __th_80 = cons([sym("cbnz"), 17, ".Lr5alp_xnx"], __th_79)
    __th_81 = cons([sym("mov-rr"), 7, 1], __th_80)
    __th_82 = cons([sym("add-r"), 11, 7, 27], __th_81)
    __th_83 = xa_r5a_lpf16_pair(True, 0, 4, __th_82)
    __th_84 = cons([sym("lbl"), ".Lr5alp_huv_in"], __th_83)
    __th_85 = cons([sym("add-r-lsl"), 7, 1, 20, 2], __th_84)
    __th_86 = cons([sym("add-r"), 11, 7, 27], __th_85)
    __th_87 = xa_r5a_lpf16_pair(True, 4, 4, __th_86)
    __th_88 = cons([sym("ubfm"), 6, 16, 0, 15], __th_87)
    __th_89 = cons([sym("movz"), 10, 0, 0], __th_88)
    __th_90 = cons([sym("bl"), ".Lr5alp_core"], __th_89)
    __th_91 = cons([sym("cbz"), 14, ".Lr5alp_xnx"], __th_90)
    __th_92 = cons([sym("add-r-lsl"), 7, 1, 20, 1], __th_91)
    __th_93 = cons([sym("add-r"), 11, 7, 27], __th_92)
    __th_94 = cons([sym("cbz"), 12, ".Lr5alp_huv_ih"], __th_93)
    __th_95 = xa_r5a_lpf16_pair(None, 2, 4, __th_94)
    __th_96 = cons([sym("b"), ".Lr5alp_xnx"], __th_95)
    __th_97 = cons([sym("lbl"), ".Lr5alp_huv_ih"], __th_96)
    __th_98 = cons([sym("add-r"), 7, 7, 20], __th_97)
    __th_99 = cons([sym("add-r"), 11, 11, 20], __th_98)
    __th_100 = xa_r5a_lpf16_pair(None, 3, 2, __th_99)
    return cons([sym("b"), ".Lr5alp_xnx"], __th_100)

# Emit AArch64 whole-plane / sliding-window VP8 NEON LPF `.Lr5a_vp8_lpfp` (`rt_r5_vp8_lpf_hw` bits16..19 == 11).
# Full 16-wide NEON for Y (16B V + zero-reload 4-edge H) AND paired U+V (8B U + 8B V in 16B!), plus unpaired 8x8 fallback.
# Entry: x0=0xB0000|(is_y<<20)|(mbw<<21)|(rows<<32)|(ft<<43)|(paired<<44), x1=base_p, x2=stride, x3=mp_b.
def xa_r5a_vp8_lpf_plane_onto(acc):
    __th_1 = acc
    __th_2 = cons([sym("lbl"), ".Lr5a_vp8_lpfp"], __th_1)
    __th_3 = cons([sym("sub-i"), 31, 31, 240], __th_2)
    __th_4 = xa_r5a_lpf16_sp_regs(sym("str-x"), 19, 27, 160, __th_3)
    __th_5 = cons([sym("str-x"), 30, 31, 232], __th_4)
    __th_6 = cons([sym("mov-rr"), 19, 1], __th_5)
    __th_7 = cons([sym("mov-rr"), 20, 2], __th_6)
    __th_8 = cons([sym("mov-rr"), 21, 3], __th_7)
    __th_9 = cons([sym("ubfm"), 22, 0, 20, 20], __th_8)
    __th_10 = cons([sym("ubfm"), 23, 0, 21, 31], __th_9)
    __th_11 = cons([sym("ubfm"), 24, 0, 32, 42], __th_10)
    __th_12 = cons([sym("ubfm"), 25, 0, 43, 43], __th_11)
    __th_13 = cons([sym("ubfm"), 26, 0, 44, 44], __th_12)
    __th_14 = cons([sym("movz"), 14, 128, 0], __th_13)
    __th_15 = cons(xa_r4a_r2(1308691456, 29, 14), __th_14)
    __th_16 = cons([sym("movz"), 27, 0, 0], __th_15)
    __th_17 = cons([sym("cbnz"), 22, ".Lr5alp_vy"], __th_16)
    __th_18 = cons([sym("cbz"), 26, ".Lr5alp_ygo"], __th_17)
    __th_19 = cons([sym("ubfm"), 27, 20, 61, 60], __th_18)
    __th_20 = cons([sym("add-r-lsl"), 27, 27, 27, 1], __th_19)
    __th_21 = cons([sym("b"), ".Lr5alp_ygo"], __th_20)
    __th_22 = cons([sym("lbl"), ".Lr5alp_vy"], __th_21)
    __th_23 = cons([sym("ubfm"), 27, 20, 61, 60], __th_22)
    __th_24 = cons([sym("lbl"), ".Lr5alp_ygo"], __th_23)
    __th_25 = cons([sym("str-x"), 31, 31, 128], __th_24)
    __th_26 = cons([sym("lbl"), ".Lr5alp_ylp"], __th_25)
    __th_27 = cons([sym("ldr-x"), 6, 31, 128], __th_26)
    __th_28 = cons([sym("cmp-r"), 6, 24], __th_27)
    __th_29 = cons([sym("bcond"), "hs", ".Lr5alp_dn"], __th_28)
    __th_30 = cons([sym("ubfm"), 7, 20, 61, 60], __th_29)
    __th_31 = cons([sym("cbz"), 22, ".Lr5alp_rs8"], __th_30)
    __th_32 = cons([sym("add-r"), 7, 7, 7], __th_31)
    __th_33 = cons([sym("lbl"), ".Lr5alp_rs8"], __th_32)
    __th_34 = cons([sym("mul"), 7, 7, 6], __th_33)
    __th_35 = cons([sym("add-r"), 7, 19, 7], __th_34)
    __th_36 = cons([sym("str-x"), 7, 31, 144], __th_35)
    __th_37 = cons([sym("str-x"), 31, 31, 136], __th_36)
    __th_38 = cons([sym("lbl"), ".Lr5alp_xlp"], __th_37)
    __th_39 = cons([sym("ldr-x"), 6, 31, 136], __th_38)
    __th_40 = cons([sym("cmp-r"), 6, 23], __th_39)
    __th_41 = cons([sym("bcond"), "hs", ".Lr5alp_ynx"], __th_40)
    __th_42 = cons([sym("ldr-x"), 7, 31, 128], __th_41)
    __th_43 = cons([sym("mul"), 7, 7, 23], __th_42)
    __th_44 = cons([sym("add-r"), 7, 7, 6], __th_43)
    __th_45 = cons([sym("ubfm"), 7, 7, 62, 61], __th_44)
    __th_46 = cons([sym("add-r"), 7, 21, 7], __th_45)
    __th_47 = cons([sym("ldr-b"), 9, 7, 0], __th_46)
    __th_48 = cons([sym("cbz"), 9, ".Lr5alp_xnx"], __th_47)
    __th_49 = cons([sym("ldr-b"), 5, 7, 1], __th_48)
    __th_50 = cons([sym("ldr-b"), 8, 7, 2], __th_49)
    __th_51 = cons([sym("ldr-b"), 17, 7, 3], __th_50)
    __th_52 = cons([sym("add-r-lsl"), 16, 5, 9, 1], __th_51)
    __th_53 = cons([sym("add-i"), 7, 16, 4], __th_52)
    __th_54 = cons([sym("ubfm"), 16, 16, 0, 7], __th_53)
    __th_55 = cons([sym("ubfm"), 7, 7, 0, 7], __th_54)
    __th_56 = cons([sym("add-r"), 16, 16, 16], __th_55)
    __th_57 = cons([sym("add-i"), 16, 16, 1], __th_56)
    __th_58 = cons([sym("add-r"), 7, 7, 7], __th_57)
    __th_59 = cons([sym("add-i"), 7, 7, 1], __th_58)
    __th_60 = cons([sym("orr-r-lsl"), 16, 16, 7, 16], __th_59)
    __th_61 = cons([sym("ldr-x"), 1, 31, 144], __th_60)
    __th_62 = cons([sym("ubfm"), 7, 6, 61, 60], __th_61)
    __th_63 = cons([sym("cbz"), 22, ".Lr5alp_ps8"], __th_62)
    __th_64 = cons([sym("add-r"), 7, 7, 7], __th_63)
    __th_65 = cons([sym("lbl"), ".Lr5alp_ps8"], __th_64)
    __th_66 = cons([sym("add-r"), 1, 1, 7], __th_65)
    __th_67 = cons([sym("str-x"), 1, 31, 152], __th_66)
    __th_68 = cons([sym("cbz"), 6, ".Lr5alp_vi"], __th_67)
    __th_69 = cons([sym("ubfm"), 6, 16, 16, 31], __th_68)
    __th_70 = cons([sym("movz"), 10, 1, 0], __th_69)
    __th_71 = cons([sym("bl"), ".Lr5alp_v16"], __th_70)
    __th_72 = cons([sym("lbl"), ".Lr5alp_vi"], __th_71)
    __th_73 = cons([sym("cbnz"), 17, ".Lr5alp_hgo"], __th_72)
    __th_74 = cons([sym("ldr-x"), 1, 31, 152], __th_73)
    __th_75 = cons([sym("add-i"), 1, 1, 4], __th_74)
    __th_76 = cons([sym("ubfm"), 6, 16, 0, 15], __th_75)
    __th_77 = cons([sym("movz"), 10, 0, 0], __th_76)
    __th_78 = cons([sym("bl"), ".Lr5alp_v16"], __th_77)
    __th_79 = cons([sym("cbz"), 22, ".Lr5alp_huv"], __th_78)
    __th_80 = cons([sym("ldr-x"), 1, 31, 152], __th_79)
    __th_81 = cons([sym("add-i"), 1, 1, 8], __th_80)
    __th_82 = cons([sym("bl"), ".Lr5alp_v16"], __th_81)
    __th_83 = cons([sym("ldr-x"), 1, 31, 152], __th_82)
    __th_84 = cons([sym("add-i"), 1, 1, 12], __th_83)
    __th_85 = cons([sym("bl"), ".Lr5alp_v16"], __th_84)
    __th_86 = cons([sym("b"), ".Lr5alp_hy"], __th_85)
    __th_87 = cons([sym("lbl"), ".Lr5alp_hgo"], __th_86)
    __th_88 = cons([sym("cbnz"), 22, ".Lr5alp_hy"], __th_87)
    __th_89 = cons([sym("b"), ".Lr5alp_huv"], __th_88)
    __th_90 = xa_r5a_lpf16_h_edges(__th_89)
    __th_91 = cons([sym("lbl"), ".Lr5alp_xnx"], __th_90)
    __th_92 = cons([sym("ldr-x"), 6, 31, 136], __th_91)
    __th_93 = cons([sym("add-i"), 6, 6, 1], __th_92)
    __th_94 = cons([sym("str-x"), 6, 31, 136], __th_93)
    __th_95 = cons([sym("b"), ".Lr5alp_xlp"], __th_94)
    __th_96 = cons([sym("lbl"), ".Lr5alp_ynx"], __th_95)
    __th_97 = cons([sym("ldr-x"), 6, 31, 128], __th_96)
    __th_98 = cons([sym("add-i"), 6, 6, 1], __th_97)
    __th_99 = cons([sym("str-x"), 6, 31, 128], __th_98)
    __th_100 = cons([sym("b"), ".Lr5alp_ylp"], __th_99)
    __th_101 = cons([sym("lbl"), ".Lr5alp_dn"], __th_100)
    __th_102 = xa_r5a_lpf16_sp_regs(sym("ldr-x"), 19, 27, 160, __th_101)
    __th_103 = cons([sym("ldr-x"), 30, 31, 232], __th_102)
    __th_104 = cons([sym("add-i"), 31, 31, 240], __th_103)
    __th_105 = cons([sym("movz"), 0, 1, 0], __th_104)
    __th_106 = cons([sym("b"), ".Lr5l_exit"], __th_105)
    __th_107 = xa_r5a_lpf16_core_and_tr(__th_106)
    return xa_r5a_lpf16_v_sub(__th_107)

# Emit 100% branchless ARMv8 VP8 bool bit decode returning 0/1 in x2 using `subs` + `csel` + `clz`. Clobbers x0, x1, x2, x6.
# local
def xa_r5a_vp8_bool_val(pfx, acc):
    __th_1 = acc
    __th_2 = cons([sym("mul"), 0, 0, 25], __th_1)
    __th_3 = cons([sym("ubfm"), 0, 0, 8, 63], __th_2)
    __th_4 = cons([sym("add-i"), 1, 0, 1], __th_3)
    __th_5 = cons([sym("sub-r"), 6, 25, 0], __th_4)
    __th_6 = cons([sym("raw-u32"), 3942769410], __th_5)
    __th_7 = cons([sym("csel"), 24, 2, 24, "hs"], __th_6)
    __th_8 = cons([sym("csel"), 25, 6, 1, "hs"], __th_7)
    __th_9 = cons([sym("cset"), 2, "hs"], __th_8)
    __th_10 = cons([sym("raw-u32"), 1522537249], __th_9)
    __th_11 = cons([sym("sub-i"), 1, 1, 24], __th_10)
    __th_12 = cons([sym("lslv"), 25, 25, 1], __th_11)
    __th_13 = cons([sym("sub-i"), 25, 25, 1], __th_12)
    __th_14 = cons([sym("lslv"), 24, 24, 1], __th_13)
    return cons([sym("sub-r"), 26, 26, 1], __th_14)

# Emit exact RFC 6386 single-block VP8 token decoder `.Lr5a_vf_dec` (straight-line fallthrough on EOB=1 -> ZERO=1 -> ONE=0 -> sign -> cblp!).
# Inputs: x3=cptr, x4=dq_dc, x5=dq_ac, x8=first_k(0/1), x9=ctx*11, x10=probs_base, x15=bands33, x16=zz,
# x20=v8tab, x22=s_lim, x23=src_p, x24=val, x25=rng_m1, x26=bits. Returns eob in x8 via `.Lr5a_vf_bret` (or `.Lr5a_vf_eof`).
# local
def xa_r5a_vp8_dec_blk(acc):
    __th_1 = acc
    __th_2 = cons([sym("lbl"), ".Lr5a_vf_dec"], __th_1)
    __th_3 = xa_r5a_vp8_refill(22, ".Lr5a_vf_eof", ".Lr5a_vd_rff", __th_2)
    __th_4 = cons([sym("ldr-rb"), 7, 15, 8, 0], __th_3)
    __th_5 = cons([sym("add-r"), 7, 7, 9], __th_4)
    __th_6 = cons([sym("add-r"), 7, 7, 10], __th_5)
    __th_7 = cons([sym("ldr-b"), 0, 7, 0], __th_6)
    __th_8 = xa_r5a_vp8_bit_j0(".Lr5a_vf_emp", ".Lr5a_vd_pzf", __th_7)
    __th_9 = cons([sym("stp-off"), 31, 31, 3, 0], __th_8)
    __th_10 = cons([sym("stp-off"), 31, 31, 3, 2], __th_9)
    __th_11 = cons([sym("lbl"), ".Lr5a_vd_cbpa"], __th_10)
    __th_12 = cons([sym("ldr-b"), 0, 7, 1], __th_11)
    __th_13 = xa_r5a_vp8_bit_j0(".Lr5a_vd_cbz", ".Lr5a_vd_pzb", __th_12)
    __th_14 = cons([sym("ldr-b"), 0, 7, 2], __th_13)
    __th_15 = xa_r5a_vp8_bit_j1(".Lr5a_vd_cbgea", ".Lr5a_vd_pzc", __th_14)
    __th_16 = cons([sym("movz"), 9, 11, 0], __th_15)
    __th_17 = cons([sym("cmp-i"), 8, 0], __th_16)
    __th_18 = cons([sym("csel"), 11, 4, 5, "eq"], __th_17)
    __th_19 = cons([sym("lbl"), ".Lr5a_vd_rfo"], __th_18)
    __th_20 = cons([sym("add-i"), 6, 25, 2], __th_19)
    __th_21 = cons([sym("ubfm"), 6, 6, 1, 63], __th_20)
    __th_22 = cons([sym("sub-i"), 0, 25, 1], __th_21)
    __th_23 = cons([sym("raw-u32"), 3943097089], __th_22)
    __th_24 = cons([sym("csel"), 24, 1, 24, "hs"], __th_23)
    __th_25 = cons([sym("csel"), 25, 0, 25, "hs"], __th_24)
    __th_26 = cons([sym("orr-bm"), 25, 25, 0, 0], __th_25)
    __th_27 = cons([sym("csneg"), 11, 11, 11, "lo"], __th_26)
    __th_28 = cons([sym("add-r"), 24, 24, 24], __th_27)
    __th_29 = cons([sym("sub-i"), 26, 26, 1], __th_28)
    __th_30 = cons([sym("ldr-rb"), 6, 16, 8, 0], __th_29)
    __th_31 = cons([sym("add-r-lsl"), 2, 3, 6, 1], __th_30)
    __th_32 = cons([sym("str-h"), 11, 2, 0], __th_31)
    __th_33 = cons([sym("add-i"), 8, 8, 1], __th_32)
    __th_34 = cons([sym("lbl"), ".Lr5a_vd_cblp"], __th_33)
    __th_35 = cons([sym("cmp-i"), 8, 16], __th_34)
    __th_36 = cons([sym("bcond"), "hs", ".Lr5a_vf_bret"], __th_35)
    __th_37 = xa_r5a_vp8_refill(22, ".Lr5a_vf_eof", ".Lr5a_vd_rfa", __th_36)
    __th_38 = cons([sym("ldr-rb"), 7, 15, 8, 0], __th_37)
    __th_39 = cons([sym("add-r"), 7, 7, 9], __th_38)
    __th_40 = cons([sym("add-r"), 7, 7, 10], __th_39)
    __th_41 = cons([sym("ldr-b"), 0, 7, 0], __th_40)
    __th_42 = xa_r5a_vp8_bit_j0(".Lr5a_vf_bret", ".Lr5a_vd_pza", __th_41)
    __th_43 = cons([sym("b"), ".Lr5a_vd_cbpa"], __th_42)
    __th_44 = cons([sym("lbl"), ".Lr5a_vd_cbz"], __th_43)
    __th_45 = cons([sym("add-i"), 8, 8, 1], __th_44)
    __th_46 = cons([sym("cmp-i"), 8, 16], __th_45)
    __th_47 = cons([sym("bcond"), "hs", ".Lr5a_vf_bret"], __th_46)
    __th_48 = xa_r5a_vp8_refill(15, ".Lr5a_vf_eof", ".Lr5a_vd_rfe", __th_47)
    __th_49 = cons([sym("ldr-rb"), 7, 15, 8, 0], __th_48)
    __th_50 = cons([sym("add-r"), 7, 7, 10], __th_49)
    __th_51 = cons([sym("b"), ".Lr5a_vd_cbpa"], __th_50)
    __th_52 = cons([sym("lbl"), ".Lr5a_vd_rf32"], __th_51)
    __th_53 = cons([sym("cmp-r"), 23, 22], __th_52)
    __th_54 = cons([sym("bcond"), "hi", ".Lr5a_vf_eof"], __th_53)
    __th_55 = cons([sym("ldr-w"), 0, 23, 0], __th_54)
    __th_56 = cons([sym("raw-u32"), 1522534400], __th_55)
    __th_57 = cons([sym("movz"), 1, 24, 0], __th_56)
    __th_58 = cons([sym("sub-r"), 1, 1, 26], __th_57)
    __th_59 = cons([sym("lslv"), 0, 0, 1], __th_58)
    __th_60 = cons([sym("orr-r"), 24, 24, 0], __th_59)
    __th_61 = cons([sym("add-i"), 26, 26, 32], __th_60)
    __th_62 = cons([sym("add-i"), 23, 23, 4], __th_61)
    __th_63 = cons([sym("ret")], __th_62)
    __th_64 = cons([sym("lbl"), ".Lr5a_vd_cbgea"], __th_63)
    __th_65 = cons([sym("movz"), 9, 22, 0], __th_64)
    __th_66 = xa_r5a_vp8_refill_c(22, ".Lr5a_vd_rfg", __th_65)
    __th_67 = cons([sym("ldr-b"), 0, 7, 3], __th_66)
    __th_68 = xa_r5a_vp8_bit_j0(".Lr5a_vd_cbtfa", ".Lr5a_vd_pda", __th_67)
    __th_69 = cons([sym("b"), ".Lr5a_vd_cbgeb"], __th_68)
    __th_70 = cons([sym("lbl"), ".Lr5a_vd_cbtfa"], __th_69)
    __th_71 = cons([sym("ldr-b"), 0, 7, 4], __th_70)
    __th_72 = xa_r5a_vp8_bit_j0(".Lr5a_vd_cbtw", ".Lr5a_vd_pdb", __th_71)
    __th_73 = cons([sym("ldr-b"), 0, 7, 5], __th_72)
    __th_74 = cons([sym("b"), ".Lr5a_vd_cbtf"], __th_73)
    __th_75 = cons([sym("lbl"), ".Lr5a_vd_cbtw"], __th_74)
    __th_76 = cons([sym("movz"), 11, 2, 0], __th_75)
    __th_77 = cons([sym("b"), ".Lr5a_vd_sign"], __th_76)
    __th_78 = cons([sym("lbl"), ".Lr5a_vd_cbtf"], __th_77)
    __th_79 = xa_r5a_vp8_bool_val(".Lr5a_vd_pdc", __th_78)
    __th_80 = cons([sym("add-i"), 11, 2, 3], __th_79)
    __th_81 = cons([sym("b"), ".Lr5a_vd_sign"], __th_80)
    __th_82 = cons([sym("lbl"), ".Lr5a_vd_cbgeb"], __th_81)
    __th_83 = xa_r5a_vp8_refill_c(22, ".Lr5a_vd_rfb", __th_82)
    __th_84 = cons([sym("ldr-b"), 0, 7, 6], __th_83)
    __th_85 = xa_r5a_vp8_bit_j0(".Lr5a_vd_cbfx", ".Lr5a_vd_pdd", __th_84)
    __th_86 = cons([sym("b"), ".Lr5a_vd_cbcat"], __th_85)
    __th_87 = cons([sym("lbl"), ".Lr5a_vd_cbfx"], __th_86)
    __th_88 = cons([sym("ldr-b"), 0, 7, 7], __th_87)
    __th_89 = xa_r5a_vp8_bit_j0(".Lr5a_vd_cbfs", ".Lr5a_vd_pde", __th_88)
    __th_90 = cons([sym("b"), ".Lr5a_vd_cbst"], __th_89)
    __th_91 = cons([sym("lbl"), ".Lr5a_vd_cbfs"], __th_90)
    __th_92 = cons([sym("movz"), 0, 159, 0], __th_91)
    __th_93 = xa_r5a_vp8_bool_val(".Lr5a_vd_pdf", __th_92)
    __th_94 = cons([sym("add-i"), 11, 2, 5], __th_93)
    __th_95 = cons([sym("b"), ".Lr5a_vd_sign"], __th_94)
    __th_96 = cons([sym("lbl"), ".Lr5a_vd_cbst"], __th_95)
    __th_97 = xa_r5a_vp8_refill_c(22, ".Lr5a_vd_rfh", __th_96)
    __th_98 = cons([sym("movz"), 0, 165, 0], __th_97)
    __th_99 = xa_r5a_vp8_bool_val(".Lr5a_vd_c2a", __th_98)
    __th_100 = cons([sym("add-r"), 11, 2, 2], __th_99)
    __th_101 = cons([sym("add-i"), 11, 11, 7], __th_100)
    __th_102 = cons([sym("movz"), 0, 145, 0], __th_101)
    __th_103 = xa_r5a_vp8_bool_val(".Lr5a_vd_c2b", __th_102)
    __th_104 = cons([sym("add-r"), 11, 11, 2], __th_103)
    __th_105 = cons([sym("b"), ".Lr5a_vd_sign"], __th_104)
    __th_106 = cons([sym("lbl"), ".Lr5a_vd_cbcat"], __th_105)
    __th_107 = cons([sym("ldr-b"), 0, 7, 8], __th_106)
    __th_108 = xa_r5a_vp8_bool_val(".Lr5a_vd_cca", __th_107)
    __th_109 = cons([sym("mov-rr"), 12, 2], __th_108)
    __th_110 = cons([sym("add-r"), 7, 7, 2], __th_109)
    __th_111 = cons([sym("ldr-b"), 0, 7, 9], __th_110)
    __th_112 = xa_r5a_vp8_bool_val(".Lr5a_vd_ccb", __th_111)
    __th_113 = cons([sym("add-r-lsl"), 12, 2, 12, 1], __th_112)
    __th_114 = cons([sym("cbnz"), 12, ".Lr5a_vd_ctb"], __th_113)
    __th_115 = cons([sym("movz"), 7, 1376, 0], __th_114)
    __th_116 = cons([sym("movz"), 13, 3, 0], __th_115)
    __th_117 = cons([sym("movz"), 14, 11, 0], __th_116)
    __th_118 = cons([sym("b"), ".Lr5a_vd_ctgo"], __th_117)
    __th_119 = cons([sym("lbl"), ".Lr5a_vd_ctb"], __th_118)
    __th_120 = cons([sym("cmp-i"), 12, 1], __th_119)
    __th_121 = cons([sym("bcond"), "ne", ".Lr5a_vd_ctc"], __th_120)
    __th_122 = cons([sym("movz"), 7, 1380, 0], __th_121)
    __th_123 = cons([sym("movz"), 13, 4, 0], __th_122)
    __th_124 = cons([sym("movz"), 14, 19, 0], __th_123)
    __th_125 = cons([sym("b"), ".Lr5a_vd_ctgo"], __th_124)
    __th_126 = cons([sym("lbl"), ".Lr5a_vd_ctc"], __th_125)
    __th_127 = cons([sym("cmp-i"), 12, 2], __th_126)
    __th_128 = cons([sym("bcond"), "ne", ".Lr5a_vd_ctd"], __th_127)
    __th_129 = cons([sym("movz"), 7, 1384, 0], __th_128)
    __th_130 = cons([sym("movz"), 13, 5, 0], __th_129)
    __th_131 = cons([sym("movz"), 14, 35, 0], __th_130)
    __th_132 = cons([sym("b"), ".Lr5a_vd_ctgo"], __th_131)
    __th_133 = cons([sym("lbl"), ".Lr5a_vd_ctd"], __th_132)
    __th_134 = cons([sym("movz"), 7, 1392, 0], __th_133)
    __th_135 = cons([sym("movz"), 13, 11, 0], __th_134)
    __th_136 = cons([sym("movz"), 14, 67, 0], __th_135)
    __th_137 = cons([sym("lbl"), ".Lr5a_vd_ctgo"], __th_136)
    __th_138 = cons([sym("add-r"), 7, 7, 20], __th_137)
    __th_139 = cons([sym("movz"), 11, 0, 0], __th_138)
    __th_140 = cons([sym("lbl"), ".Lr5a_vd_ctlp"], __th_139)
    __th_141 = cons([sym("cbz"), 13, ".Lr5a_vd_ctdn"], __th_140)
    __th_142 = cons([sym("sub-i"), 13, 13, 1], __th_141)
    __th_143 = xa_r5a_vp8_refill_c(22, ".Lr5a_vd_rfc", __th_142)
    __th_144 = cons([sym("ldr-b"), 0, 7, 0], __th_143)
    __th_145 = cons([sym("add-i"), 7, 7, 1], __th_144)
    __th_146 = xa_r5a_vp8_bool_val(".Lr5a_vd_ctb1", __th_145)
    __th_147 = cons([sym("add-r-lsl"), 11, 2, 11, 1], __th_146)
    __th_148 = cons([sym("b"), ".Lr5a_vd_ctlp"], __th_147)
    __th_149 = cons([sym("lbl"), ".Lr5a_vd_ctdn"], __th_148)
    __th_150 = cons([sym("add-r"), 11, 11, 14], __th_149)
    __th_151 = cons([sym("lbl"), ".Lr5a_vd_sign"], __th_150)
    __th_152 = xa_r5a_vp8_refill_c(1, ".Lr5a_vd_rfd", __th_151)
    __th_153 = cons([sym("cmp-i"), 8, 0], __th_152)
    __th_154 = cons([sym("csel"), 0, 4, 5, "eq"], __th_153)
    __th_155 = cons([sym("mul"), 11, 11, 0], __th_154)
    return cons([sym("b"), ".Lr5a_vd_rfo"], __th_155)

# Emit in-register 4x4 s32 NEON transpose on v0..v3 using caller-saved v4..v7 scratch.
# local
def xa_r5a_vp8_trn4(acc):
    __th_1 = acc
    __th_2 = cons(xa_r4a_r3(1317021696, 4, 0, 1), __th_1)
    __th_3 = cons(xa_r4a_r3(1317038080, 5, 0, 1), __th_2)
    __th_4 = cons(xa_r4a_r3(1317021696, 6, 2, 3), __th_3)
    __th_5 = cons(xa_r4a_r3(1317038080, 7, 2, 3), __th_4)
    __th_6 = cons(xa_r4a_r3(1321216000, 0, 4, 6), __th_5)
    __th_7 = cons(xa_r4a_r3(1321216000, 1, 5, 7), __th_6)
    __th_8 = cons(xa_r4a_r3(1321232384, 2, 4, 6), __th_7)
    return cons(xa_r4a_r3(1321232384, 3, 5, 7), __th_8)

# Emit overflow-free 64-bit widening multiply-shift-right-16: `vd.4s = (vn.4s * vc.4s) >> 16` via smull/smull2 + shrn/shrn2.
# local
def xa_r5a_vp8_smul16(vd, vn, vc, acc):
    __th_1 = acc
    __th_2 = cons(xa_r4a_r3(245415936, 16, vn, vc), __th_1)
    __th_3 = cons(xa_r4a_r3(1319157760, 17, vn, vc), __th_2)
    __th_4 = cons(xa_r4a_r2(254837760, vd, 16), __th_3)
    return cons(xa_r4a_r2(1328579584, vd, 17), __th_4)

# Emit exact RFC 6386 4x4 VP8 IDCT add `.Lr5a_vi_sub(x0=cptr, x1=dst, x2=stride, x3=eob)`.
# Frameless NEON DC-only fast path (eob <= 1) + ZERO-STACK 4-wide NEON full IDCT (exact for all i16 [-32768..32767]!).
# local
def xa_r5a_vp8_idct_one(acc):
    __th_1 = acc
    __th_2 = cons([sym("lbl"), ".Lr5a_vi_sub"], __th_1)
    __th_3 = cons([sym("ldr-h"), 4, 0, 0], __th_2)
    __th_4 = cons([sym("sbfm"), 4, 4, 0, 15], __th_3)
    __th_5 = cons([sym("cmp-i"), 3, 1], __th_4)
    __th_6 = cons([sym("bcond"), "gt", ".Lr5a_vi_full"], __th_5)
    __th_7 = cons([sym("add-i"), 4, 4, 4], __th_6)
    __th_8 = cons([sym("sbfm"), 4, 4, 3, 63], __th_7)
    __th_9 = cons([sym("cbz"), 4, ".Lr5a_vi_zret"], __th_8)
    __th_10 = cons([sym("mov-rr"), 5, 1], __th_9)
    __th_11 = cons([sym("ldr-w"), 6, 5, 0], __th_10)
    __th_12 = cons([sym("add-r"), 5, 5, 2], __th_11)
    __th_13 = cons([sym("ldr-w"), 7, 5, 0], __th_12)
    __th_14 = cons([sym("orr-r-lsl"), 6, 6, 7, 32], __th_13)
    __th_15 = cons([sym("add-r"), 5, 5, 2], __th_14)
    __th_16 = cons([sym("ldr-w"), 7, 5, 0], __th_15)
    __th_17 = cons([sym("add-r"), 5, 5, 2], __th_16)
    __th_18 = cons([sym("ldr-w"), 8, 5, 0], __th_17)
    __th_19 = cons([sym("orr-r-lsl"), 7, 7, 8, 32], __th_18)
    __th_20 = cons([sym("raw-u32"), 1308757121], __th_19)
    __th_21 = cons([sym("raw-u32"), 2657550528], __th_20)
    __th_22 = cons([sym("raw-u32"), 2657550562], __th_21)
    __th_23 = cons([sym("raw-u32"), 789095424], __th_22)
    __th_24 = cons([sym("raw-u32"), 789095490], __th_23)
    __th_25 = cons([sym("raw-u32"), 1314982912], __th_24)
    __th_26 = cons([sym("raw-u32"), 1314982978], __th_25)
    __th_27 = cons([sym("raw-u32"), 773924864], __th_26)
    __th_28 = cons([sym("raw-u32"), 1847666752], __th_27)
    __th_29 = cons([sym("raw-u32"), 1309162502], __th_28)
    __th_30 = cons([sym("raw-u32"), 1310211079], __th_29)
    __th_31 = cons([sym("str-w"), 6, 1, 0], __th_30)
    __th_32 = cons([sym("ubfm"), 6, 6, 32, 63], __th_31)
    __th_33 = cons([sym("add-r"), 1, 1, 2], __th_32)
    __th_34 = cons([sym("str-w"), 6, 1, 0], __th_33)
    __th_35 = cons([sym("add-r"), 1, 1, 2], __th_34)
    __th_36 = cons([sym("str-w"), 7, 1, 0], __th_35)
    __th_37 = cons([sym("ubfm"), 7, 7, 32, 63], __th_36)
    __th_38 = cons([sym("add-r"), 1, 1, 2], __th_37)
    __th_39 = cons([sym("str-w"), 7, 1, 0], __th_38)
    __th_40 = cons([sym("lbl"), ".Lr5a_vi_zret"], __th_39)
    __th_41 = cons([sym("ret")], __th_40)
    __th_42 = cons([sym("lbl"), ".Lr5a_vi_full"], __th_41)
    __th_43 = cons([sym("ldr-q"), 0, 0, 0], __th_42)
    __th_44 = cons([sym("ldr-q"), 2, 0, 16], __th_43)
    __th_45 = cons(xa_r4a_r2(1326490624, 1, 0), __th_44)
    __th_46 = cons(xa_r4a_r2(252748800, 0, 0), __th_45)
    __th_47 = cons(xa_r4a_r2(1326490624, 3, 2), __th_46)
    __th_48 = cons(xa_r4a_r2(252748800, 2, 2), __th_47)
    __th_49 = cons([sym("v-add"), sym("s4"), 4, 0, 2], __th_48)
    __th_50 = cons([sym("v-sub"), sym("s4"), 5, 0, 2], __th_49)
    __th_51 = cons([sym("v-mul"), sym("s4"), 6, 1, 25], __th_50)
    __th_52 = cons([sym("v-sshr"), sym("s4"), 6, 6, 16], __th_51)
    __th_53 = cons([sym("v-mul"), sym("s4"), 7, 3, 24], __th_52)
    __th_54 = cons([sym("v-sshr"), sym("s4"), 7, 7, 16], __th_53)
    __th_55 = cons([sym("v-add"), sym("s4"), 7, 7, 3], __th_54)
    __th_56 = cons([sym("v-sub"), sym("s4"), 6, 6, 7], __th_55)
    __th_57 = cons([sym("v-mul"), sym("s4"), 7, 1, 24], __th_56)
    __th_58 = cons([sym("v-sshr"), sym("s4"), 7, 7, 16], __th_57)
    __th_59 = cons([sym("v-add"), sym("s4"), 7, 7, 1], __th_58)
    __th_60 = cons([sym("v-mul"), sym("s4"), 16, 3, 25], __th_59)
    __th_61 = cons([sym("v-sshr"), sym("s4"), 16, 16, 16], __th_60)
    __th_62 = cons([sym("v-add"), sym("s4"), 7, 7, 16], __th_61)
    __th_63 = cons([sym("v-add"), sym("s4"), 0, 4, 7], __th_62)
    __th_64 = cons([sym("v-add"), sym("s4"), 1, 5, 6], __th_63)
    __th_65 = cons([sym("v-sub"), sym("s4"), 2, 5, 6], __th_64)
    __th_66 = cons([sym("v-sub"), sym("s4"), 3, 4, 7], __th_65)
    __th_67 = xa_r5a_vp8_trn4(__th_66)
    __th_68 = cons([sym("v-add"), sym("s4"), 0, 0, 26], __th_67)
    __th_69 = cons([sym("v-add"), sym("s4"), 4, 0, 2], __th_68)
    __th_70 = cons([sym("v-sub"), sym("s4"), 5, 0, 2], __th_69)
    __th_71 = xa_r5a_vp8_smul16(6, 1, 25, __th_70)
    __th_72 = xa_r5a_vp8_smul16(7, 3, 24, __th_71)
    __th_73 = cons([sym("v-add"), sym("s4"), 7, 7, 3], __th_72)
    __th_74 = cons([sym("v-sub"), sym("s4"), 6, 6, 7], __th_73)
    __th_75 = xa_r5a_vp8_smul16(7, 1, 24, __th_74)
    __th_76 = cons([sym("v-add"), sym("s4"), 7, 7, 1], __th_75)
    __th_77 = xa_r5a_vp8_smul16(18, 3, 25, __th_76)
    __th_78 = cons([sym("v-add"), sym("s4"), 7, 7, 18], __th_77)
    __th_79 = cons([sym("v-add"), sym("s4"), 0, 4, 7], __th_78)
    __th_80 = cons([sym("v-sshr"), sym("s4"), 0, 0, 3], __th_79)
    __th_81 = cons([sym("v-add"), sym("s4"), 1, 5, 6], __th_80)
    __th_82 = cons([sym("v-sshr"), sym("s4"), 1, 1, 3], __th_81)
    __th_83 = cons([sym("v-sub"), sym("s4"), 2, 5, 6], __th_82)
    __th_84 = cons([sym("v-sshr"), sym("s4"), 2, 2, 3], __th_83)
    __th_85 = cons([sym("v-sub"), sym("s4"), 3, 4, 7], __th_84)
    __th_86 = cons([sym("v-sshr"), sym("s4"), 3, 3, 3], __th_85)
    __th_87 = xa_r5a_vp8_trn4(__th_86)
    __th_88 = cons(xa_r4a_r2(241256448, 0, 0), __th_87)
    __th_89 = cons(xa_r4a_r2(1314998272, 0, 1), __th_88)
    __th_90 = cons(xa_r4a_r2(241256448, 2, 2), __th_89)
    __th_91 = cons(xa_r4a_r2(1314998272, 2, 3), __th_90)
    __th_92 = cons([sym("mov-rr"), 5, 1], __th_91)
    __th_93 = cons([sym("ldr-w"), 6, 5, 0], __th_92)
    __th_94 = cons([sym("add-r"), 5, 5, 2], __th_93)
    __th_95 = cons([sym("ldr-w"), 7, 5, 0], __th_94)
    __th_96 = cons([sym("orr-r-lsl"), 6, 6, 7, 32], __th_95)
    __th_97 = cons([sym("add-r"), 5, 5, 2], __th_96)
    __th_98 = cons([sym("ldr-w"), 7, 5, 0], __th_97)
    __th_99 = cons([sym("add-r"), 5, 5, 2], __th_98)
    __th_100 = cons([sym("ldr-w"), 8, 5, 0], __th_99)
    __th_101 = cons([sym("orr-r-lsl"), 7, 7, 8, 32], __th_100)
    __th_102 = cons(xa_r4a_r2(2657550336, 4, 6), __th_101)
    __th_103 = cons(xa_r4a_r2(1310202880, 4, 7), __th_102)
    __th_104 = cons(xa_r4a_r2(1862837248, 5, 4), __th_103)
    __th_105 = cons(xa_r4a_r2(789095424, 4, 4), __th_104)
    __th_106 = cons(xa_r4a_r3(1314917376, 4, 4, 0), __th_105)
    __th_107 = cons(xa_r4a_r3(1314917376, 5, 5, 2), __th_106)
    __th_108 = cons(xa_r4a_r2(773924864, 4, 4), __th_107)
    __th_109 = cons(xa_r4a_r2(1847666688, 4, 5), __th_108)
    __th_110 = cons([sym("v-umov-d"), 6, 4, 0], __th_109)
    __th_111 = cons([sym("v-umov-d"), 7, 4, 1], __th_110)
    __th_112 = cons([sym("str-w"), 6, 1, 0], __th_111)
    __th_113 = cons([sym("ubfm"), 6, 6, 32, 63], __th_112)
    __th_114 = cons([sym("add-r"), 1, 1, 2], __th_113)
    __th_115 = cons([sym("str-w"), 6, 1, 0], __th_114)
    __th_116 = cons([sym("add-r"), 1, 1, 2], __th_115)
    __th_117 = cons([sym("str-w"), 7, 1, 0], __th_116)
    __th_118 = cons([sym("ubfm"), 7, 7, 32, 63], __th_117)
    __th_119 = cons([sym("add-r"), 1, 1, 2], __th_118)
    __th_120 = cons([sym("str-w"), 7, 1, 0], __th_119)
    return cons([sym("ret")], __th_120)

# Emit exact RFC 6386 16x16 & 8x8 VP8 intra predictor `.Lr5a_psq(x0=mode, x1=dst, x2=stride, x3=sz, x4=has_top, x5=has_left)`.
# Vectorized ARMv8.0 NEON DC top sum (`uaddlv`), 16B/8B fill/V/H stores, and branchless NEON `TM_PRED`!
# local
def xa_r5a_vp8_pred_sq(acc):
    __th_1 = acc
    __th_2 = cons([sym("lbl"), ".Lr5a_psq"], __th_1)
    __th_3 = cons([sym("cbnz"), 0, ".Lr5a_ps_nv"], __th_2)
    __th_4 = cons([sym("orr-r"), 6, 4, 5], __th_3)
    __th_5 = cons([sym("cbnz"), 6, ".Lr5a_ps_dcs"], __th_4)
    __th_6 = cons([sym("movz"), 0, 128, 0], __th_5)
    __th_7 = cons([sym("b"), ".Lr5a_ps_fill"], __th_6)
    __th_8 = cons([sym("lbl"), ".Lr5a_ps_dcs"], __th_7)
    __th_9 = cons([sym("movz"), 0, 0, 0], __th_8)
    __th_10 = cons([sym("cbz"), 4, ".Lr5a_ps_dcl"], __th_9)
    __th_11 = cons([sym("sub-r"), 6, 1, 2], __th_10)
    __th_12 = cons([sym("cmp-i"), 3, 16], __th_11)
    __th_13 = cons([sym("bcond"), "ne", ".Lr5a_ps_dct8"], __th_12)
    __th_14 = cons([sym("ldr-q"), 0, 6, 0], __th_13)
    __th_15 = cons(xa_r4a_r2(1848653824, 0, 0), __th_14)
    __th_16 = cons([sym("v-umov-h"), 0, 0, 0], __th_15)
    __th_17 = cons([sym("b"), ".Lr5a_ps_dcl"], __th_16)
    __th_18 = cons([sym("lbl"), ".Lr5a_ps_dct8"], __th_17)
    __th_19 = cons([sym("ldr-d"), 0, 6, 0], __th_18)
    __th_20 = cons(xa_r4a_r2(774912000, 0, 0), __th_19)
    __th_21 = cons([sym("v-umov-h"), 0, 0, 0], __th_20)
    __th_22 = cons([sym("lbl"), ".Lr5a_ps_dcl"], __th_21)
    __th_23 = cons([sym("cbz"), 5, ".Lr5a_ps_dcd"], __th_22)
    __th_24 = cons([sym("sub-i"), 6, 1, 1], __th_23)
    __th_25 = cons([sym("mov-rr"), 7, 3], __th_24)
    __th_26 = cons([sym("lbl"), ".Lr5a_ps_dclp"], __th_25)
    __th_27 = cons([sym("ldr-b"), 8, 6, 0], __th_26)
    __th_28 = cons([sym("add-r"), 0, 0, 8], __th_27)
    __th_29 = cons([sym("add-r"), 6, 6, 2], __th_28)
    __th_30 = cons([sym("sub-i"), 7, 7, 1], __th_29)
    __th_31 = cons([sym("cbnz"), 7, ".Lr5a_ps_dclp"], __th_30)
    __th_32 = cons([sym("lbl"), ".Lr5a_ps_dcd"], __th_31)
    __th_33 = cons([sym("and-r"), 6, 4, 5], __th_32)
    __th_34 = cons([sym("cbz"), 6, ".Lr5a_ps_dco"], __th_33)
    __th_35 = cons([sym("add-r"), 0, 0, 3], __th_34)
    __th_36 = cons([sym("movz"), 6, 4, 0], __th_35)
    __th_37 = cons([sym("cmp-i"), 3, 16], __th_36)
    __th_38 = cons([sym("bcond"), "ne", ".Lr5a_ps_sh"], __th_37)
    __th_39 = cons([sym("movz"), 6, 5, 0], __th_38)
    __th_40 = cons([sym("b"), ".Lr5a_ps_sh"], __th_39)
    __th_41 = cons([sym("lbl"), ".Lr5a_ps_dco"], __th_40)
    __th_42 = cons([sym("ubfm"), 7, 3, 1, 63], __th_41)
    __th_43 = cons([sym("add-r"), 0, 0, 7], __th_42)
    __th_44 = cons([sym("movz"), 6, 3, 0], __th_43)
    __th_45 = cons([sym("cmp-i"), 3, 16], __th_44)
    __th_46 = cons([sym("bcond"), "ne", ".Lr5a_ps_sh"], __th_45)
    __th_47 = cons([sym("movz"), 6, 4, 0], __th_46)
    __th_48 = cons([sym("lbl"), ".Lr5a_ps_sh"], __th_47)
    __th_49 = cons([sym("lsrv"), 0, 0, 6], __th_48)
    __th_50 = cons([sym("lbl"), ".Lr5a_ps_fill"], __th_49)
    __th_51 = cons([sym("v-dup-gpr"), sym("b16"), 0, 0], __th_50)
    __th_52 = cons([sym("mov-rr"), 6, 1], __th_51)
    __th_53 = cons([sym("mov-rr"), 7, 3], __th_52)
    __th_54 = cons([sym("cmp-i"), 3, 16], __th_53)
    __th_55 = cons([sym("bcond"), "ne", ".Lr5a_ps_f8"], __th_54)
    __th_56 = cons([sym("lbl"), ".Lr5a_ps_f16"], __th_55)
    __th_57 = cons([sym("str-q"), 0, 6, 0], __th_56)
    __th_58 = cons([sym("add-r"), 6, 6, 2], __th_57)
    __th_59 = cons([sym("sub-i"), 7, 7, 1], __th_58)
    __th_60 = cons([sym("cbnz"), 7, ".Lr5a_ps_f16"], __th_59)
    __th_61 = cons([sym("ret")], __th_60)
    __th_62 = cons([sym("lbl"), ".Lr5a_ps_f8"], __th_61)
    __th_63 = cons([sym("str-d"), 0, 6, 0], __th_62)
    __th_64 = cons([sym("add-r"), 6, 6, 2], __th_63)
    __th_65 = cons([sym("sub-i"), 7, 7, 1], __th_64)
    __th_66 = cons([sym("cbnz"), 7, ".Lr5a_ps_f8"], __th_65)
    __th_67 = cons([sym("ret")], __th_66)
    __th_68 = cons([sym("lbl"), ".Lr5a_ps_nv"], __th_67)
    __th_69 = cons([sym("cmp-i"), 0, 2], __th_68)
    __th_70 = cons([sym("bcond"), "ne", ".Lr5a_ps_nh"], __th_69)
    __th_71 = cons([sym("cbnz"), 4, ".Lr5a_ps_vt"], __th_70)
    __th_72 = cons([sym("movz"), 0, 127, 0], __th_71)
    __th_73 = cons([sym("b"), ".Lr5a_ps_fill"], __th_72)
    __th_74 = cons([sym("lbl"), ".Lr5a_ps_vt"], __th_73)
    __th_75 = cons([sym("sub-r"), 8, 1, 2], __th_74)
    __th_76 = cons([sym("mov-rr"), 6, 1], __th_75)
    __th_77 = cons([sym("mov-rr"), 7, 3], __th_76)
    __th_78 = cons([sym("cmp-i"), 3, 16], __th_77)
    __th_79 = cons([sym("bcond"), "ne", ".Lr5a_ps_v8"], __th_78)
    __th_80 = cons([sym("ldr-q"), 0, 8, 0], __th_79)
    __th_81 = cons([sym("lbl"), ".Lr5a_ps_v16"], __th_80)
    __th_82 = cons([sym("str-q"), 0, 6, 0], __th_81)
    __th_83 = cons([sym("add-r"), 6, 6, 2], __th_82)
    __th_84 = cons([sym("sub-i"), 7, 7, 1], __th_83)
    __th_85 = cons([sym("cbnz"), 7, ".Lr5a_ps_v16"], __th_84)
    __th_86 = cons([sym("ret")], __th_85)
    __th_87 = cons([sym("lbl"), ".Lr5a_ps_v8"], __th_86)
    __th_88 = cons([sym("ldr-d"), 0, 8, 0], __th_87)
    __th_89 = cons([sym("lbl"), ".Lr5a_ps_v8l"], __th_88)
    __th_90 = cons([sym("str-d"), 0, 6, 0], __th_89)
    __th_91 = cons([sym("add-r"), 6, 6, 2], __th_90)
    __th_92 = cons([sym("sub-i"), 7, 7, 1], __th_91)
    __th_93 = cons([sym("cbnz"), 7, ".Lr5a_ps_v8l"], __th_92)
    __th_94 = cons([sym("ret")], __th_93)
    __th_95 = cons([sym("lbl"), ".Lr5a_ps_nh"], __th_94)
    __th_96 = cons([sym("cmp-i"), 0, 3], __th_95)
    __th_97 = cons([sym("bcond"), "ne", ".Lr5a_ps_tm"], __th_96)
    __th_98 = cons([sym("cbnz"), 5, ".Lr5a_ps_hl"], __th_97)
    __th_99 = cons([sym("movz"), 0, 129, 0], __th_98)
    __th_100 = cons([sym("b"), ".Lr5a_ps_fill"], __th_99)
    __th_101 = cons([sym("lbl"), ".Lr5a_ps_hl"], __th_100)
    __th_102 = cons([sym("mov-rr"), 6, 1], __th_101)
    __th_103 = cons([sym("mov-rr"), 7, 3], __th_102)
    __th_104 = cons([sym("cmp-i"), 3, 16], __th_103)
    __th_105 = cons([sym("bcond"), "ne", ".Lr5a_ps_h8"], __th_104)
    __th_106 = cons([sym("lbl"), ".Lr5a_ps_h16"], __th_105)
    __th_107 = cons([sym("sub-i"), 8, 6, 1], __th_106)
    __th_108 = cons([sym("ldr-b"), 0, 8, 0], __th_107)
    __th_109 = cons([sym("v-dup-gpr"), sym("b16"), 0, 0], __th_108)
    __th_110 = cons([sym("str-q"), 0, 6, 0], __th_109)
    __th_111 = cons([sym("add-r"), 6, 6, 2], __th_110)
    __th_112 = cons([sym("sub-i"), 7, 7, 1], __th_111)
    __th_113 = cons([sym("cbnz"), 7, ".Lr5a_ps_h16"], __th_112)
    __th_114 = cons([sym("ret")], __th_113)
    __th_115 = cons([sym("lbl"), ".Lr5a_ps_h8"], __th_114)
    __th_116 = cons([sym("sub-i"), 8, 6, 1], __th_115)
    __th_117 = cons([sym("ldr-b"), 0, 8, 0], __th_116)
    __th_118 = cons([sym("v-dup-gpr"), sym("b16"), 0, 0], __th_117)
    __th_119 = cons([sym("str-d"), 0, 6, 0], __th_118)
    __th_120 = cons([sym("add-r"), 6, 6, 2], __th_119)
    __th_121 = cons([sym("sub-i"), 7, 7, 1], __th_120)
    __th_122 = cons([sym("cbnz"), 7, ".Lr5a_ps_h8"], __th_121)
    __th_123 = cons([sym("ret")], __th_122)
    __th_124 = cons([sym("lbl"), ".Lr5a_ps_tm"], __th_123)
    __th_125 = cons([sym("movz"), 9, 127, 0], __th_124)
    __th_126 = cons([sym("cbz"), 4, ".Lr5a_ps_tmnt"], __th_125)
    __th_127 = cons([sym("sub-r"), 10, 1, 2], __th_126)
    __th_128 = cons([sym("movz"), 9, 129, 0], __th_127)
    __th_129 = cons([sym("cbz"), 5, ".Lr5a_ps_tmtld"], __th_128)
    __th_130 = cons([sym("sub-i"), 8, 10, 1], __th_129)
    __th_131 = cons([sym("ldr-b"), 9, 8, 0], __th_130)
    __th_132 = cons([sym("lbl"), ".Lr5a_ps_tmtld"], __th_131)
    __th_133 = cons([sym("cmp-i"), 3, 16], __th_132)
    __th_134 = cons([sym("bcond"), "ne", ".Lr5a_ps_tmt8"], __th_133)
    __th_135 = cons([sym("ldr-q"), 0, 10, 0], __th_134)
    __th_136 = cons(xa_r4a_r2(1862837248, 1, 0), __th_135)
    __th_137 = cons(xa_r4a_r2(789095424, 0, 0), __th_136)
    __th_138 = cons([sym("b"), ".Lr5a_ps_tmgo"], __th_137)
    __th_139 = cons([sym("lbl"), ".Lr5a_ps_tmt8"], __th_138)
    __th_140 = cons([sym("ldr-d"), 0, 10, 0], __th_139)
    __th_141 = cons(xa_r4a_r2(789095424, 0, 0), __th_140)
    __th_142 = cons([sym("b"), ".Lr5a_ps_tmgo"], __th_141)
    __th_143 = cons([sym("lbl"), ".Lr5a_ps_tmnt"], __th_142)
    __th_144 = cons([sym("v-dup-gpr"), sym("h8"), 0, 9], __th_143)
    __th_145 = cons([sym("v-mov"), 1, 0], __th_144)
    __th_146 = cons([sym("lbl"), ".Lr5a_ps_tmgo"], __th_145)
    __th_147 = cons([sym("v-dup-gpr"), sym("h8"), 2, 9], __th_146)
    __th_148 = cons([sym("v-sub"), sym("h8"), 0, 0, 2], __th_147)
    __th_149 = cons([sym("mov-rr"), 6, 1], __th_148)
    __th_150 = cons([sym("mov-rr"), 7, 3], __th_149)
    __th_151 = cons([sym("cmp-i"), 3, 16], __th_150)
    __th_152 = cons([sym("bcond"), "ne", ".Lr5a_ps_tm8"], __th_151)
    __th_153 = cons([sym("v-sub"), sym("h8"), 1, 1, 2], __th_152)
    __th_154 = cons([sym("cbz"), 5, ".Lr5a_ps_tm16nl"], __th_153)
    __th_155 = cons([sym("lbl"), ".Lr5a_ps_tm16"], __th_154)
    __th_156 = cons([sym("sub-i"), 8, 6, 1], __th_155)
    __th_157 = cons([sym("ldr-b"), 11, 8, 0], __th_156)
    __th_158 = cons([sym("v-dup-gpr"), sym("h8"), 3, 11], __th_157)
    __th_159 = cons([sym("v-add"), sym("h8"), 4, 0, 3], __th_158)
    __th_160 = cons([sym("v-add"), sym("h8"), 5, 1, 3], __th_159)
    __th_161 = cons(xa_r4a_r2(773924864, 4, 4), __th_160)
    __th_162 = cons(xa_r4a_r2(1847666688, 4, 5), __th_161)
    __th_163 = cons([sym("str-q"), 4, 6, 0], __th_162)
    __th_164 = cons([sym("add-r"), 6, 6, 2], __th_163)
    __th_165 = cons([sym("sub-i"), 7, 7, 1], __th_164)
    __th_166 = cons([sym("cbnz"), 7, ".Lr5a_ps_tm16"], __th_165)
    __th_167 = cons([sym("ret")], __th_166)
    __th_168 = cons([sym("lbl"), ".Lr5a_ps_tm16nl"], __th_167)
    __th_169 = cons([sym("movz"), 11, 129, 0], __th_168)
    __th_170 = cons([sym("v-dup-gpr"), sym("h8"), 3, 11], __th_169)
    __th_171 = cons([sym("v-add"), sym("h8"), 4, 0, 3], __th_170)
    __th_172 = cons([sym("v-add"), sym("h8"), 5, 1, 3], __th_171)
    __th_173 = cons(xa_r4a_r2(773924864, 4, 4), __th_172)
    __th_174 = cons(xa_r4a_r2(1847666688, 4, 5), __th_173)
    __th_175 = cons([sym("lbl"), ".Lr5a_ps_tm16f"], __th_174)
    __th_176 = cons([sym("str-q"), 4, 6, 0], __th_175)
    __th_177 = cons([sym("add-r"), 6, 6, 2], __th_176)
    __th_178 = cons([sym("sub-i"), 7, 7, 1], __th_177)
    __th_179 = cons([sym("cbnz"), 7, ".Lr5a_ps_tm16f"], __th_178)
    __th_180 = cons([sym("ret")], __th_179)
    __th_181 = cons([sym("lbl"), ".Lr5a_ps_tm8"], __th_180)
    __th_182 = cons([sym("cbz"), 5, ".Lr5a_ps_tm8nl"], __th_181)
    __th_183 = cons([sym("lbl"), ".Lr5a_ps_tm8l"], __th_182)
    __th_184 = cons([sym("sub-i"), 8, 6, 1], __th_183)
    __th_185 = cons([sym("ldr-b"), 11, 8, 0], __th_184)
    __th_186 = cons([sym("v-dup-gpr"), sym("h8"), 3, 11], __th_185)
    __th_187 = cons([sym("v-add"), sym("h8"), 4, 0, 3], __th_186)
    __th_188 = cons(xa_r4a_r2(773924864, 4, 4), __th_187)
    __th_189 = cons([sym("str-d"), 4, 6, 0], __th_188)
    __th_190 = cons([sym("add-r"), 6, 6, 2], __th_189)
    __th_191 = cons([sym("sub-i"), 7, 7, 1], __th_190)
    __th_192 = cons([sym("cbnz"), 7, ".Lr5a_ps_tm8l"], __th_191)
    __th_193 = cons([sym("ret")], __th_192)
    __th_194 = cons([sym("lbl"), ".Lr5a_ps_tm8nl"], __th_193)
    __th_195 = cons([sym("movz"), 11, 129, 0], __th_194)
    __th_196 = cons([sym("v-dup-gpr"), sym("h8"), 3, 11], __th_195)
    __th_197 = cons([sym("v-add"), sym("h8"), 4, 0, 3], __th_196)
    __th_198 = cons(xa_r4a_r2(773924864, 4, 4), __th_197)
    __th_199 = cons([sym("lbl"), ".Lr5a_ps_tm8f"], __th_198)
    __th_200 = cons([sym("str-d"), 4, 6, 0], __th_199)
    __th_201 = cons([sym("add-r"), 6, 6, 2], __th_200)
    __th_202 = cons([sym("sub-i"), 7, 7, 1], __th_201)
    __th_203 = cons([sym("cbnz"), 7, ".Lr5a_ps_tm8f"], __th_202)
    return cons([sym("ret")], __th_203)

# Helper: store 4x4 u32 rows to [x1] stride x2 (splat=t: 4x w4; splat=nil: lo/hi w6 then lo/hi w7).
# local
def xa_r5a_st4x4(splat_p, acc):
    if al_truthy(splat_p):
        __th_1 = acc
        __th_2 = cons([sym("str-w"), 4, 1, 0], __th_1)
        __th_3 = cons([sym("add-r"), 1, 1, 2], __th_2)
        __th_4 = cons([sym("str-w"), 4, 1, 0], __th_3)
        __th_5 = cons([sym("add-r"), 1, 1, 2], __th_4)
        __th_6 = cons([sym("str-w"), 4, 1, 0], __th_5)
        __th_7 = cons([sym("add-r"), 1, 1, 2], __th_6)
        return cons([sym("str-w"), 4, 1, 0], __th_7)
    else:
        __th_1 = acc
        __th_2 = cons([sym("str-w"), 6, 1, 0], __th_1)
        __th_3 = cons([sym("ubfm"), 6, 6, 32, 63], __th_2)
        __th_4 = cons([sym("add-r"), 1, 1, 2], __th_3)
        __th_5 = cons([sym("str-w"), 6, 1, 0], __th_4)
        __th_6 = cons([sym("add-r"), 1, 1, 2], __th_5)
        __th_7 = cons([sym("str-w"), 7, 1, 0], __th_6)
        __th_8 = cons([sym("ubfm"), 7, 7, 32, 63], __th_7)
        __th_9 = cons([sym("add-r"), 1, 1, 2], __th_8)
        return cons([sym("str-w"), 7, 1, 0], __th_9)

# Emit branchless NEON 4x4 TrueMotion core (`w4=[L0..L3]`, `w5=[T0..T3]`, `x6=A` -> store 4x4 to `[x1]`, stride `x2`).
# local
def xa_r5a_vp8_tm4(acc):
    __th_1 = acc
    __th_2 = cons([sym("fmov-sx"), 0, 5], __th_1)
    __th_3 = cons(xa_r4a_r2(789095424, 0, 0), __th_2)
    __th_4 = cons([sym("v-dup-gpr"), sym("h8"), 2, 6], __th_3)
    __th_5 = cons([sym("v-sub"), sym("h8"), 0, 0, 2], __th_4)
    __th_6 = cons(xa_r4a_r2(1309148160, 0, 0), __th_5)
    __th_7 = cons([sym("fmov-sx"), 1, 4], __th_6)
    __th_8 = cons(xa_r4a_r2(789095424, 1, 1), __th_7)
    __th_9 = cons(xa_r4a_r3(1312831488, 1, 1, 1), __th_8)
    __th_10 = cons(xa_r4a_r3(1312831488, 2, 1, 1), __th_9)
    __th_11 = cons(xa_r4a_r3(1312847872, 3, 1, 1), __th_10)
    __th_12 = cons([sym("v-add"), sym("h8"), 2, 2, 0], __th_11)
    __th_13 = cons([sym("v-add"), sym("h8"), 3, 3, 0], __th_12)
    __th_14 = cons(xa_r4a_r2(773924864, 2, 2), __th_13)
    __th_15 = cons(xa_r4a_r2(1847666688, 2, 3), __th_14)
    __th_16 = cons([sym("v-umov-d"), 6, 2, 0], __th_15)
    __th_17 = cons([sym("v-umov-d"), 7, 2, 1], __th_16)
    return xa_r5a_st4x4(None, __th_17)

# Emit exact RFC 6386 4x4 VP8 intra predictor `.Lr5a_p4(x0=mode, x1=dst, x2=stride, x3=flags)` part A: frameless B_DC/B_TM + border!
# local
def xa_r5a_vp8_pred4x4_a(acc):
    __th_1 = acc
    __th_2 = cons([sym("lbl"), ".Lr5a_p4"], __th_1)
    __th_3 = cons([sym("cmp-i"), 0, 1], __th_2)
    __th_4 = cons([sym("bcond"), "hi", ".Lr5a_p4_slow"], __th_3)
    __th_5 = cons([sym("ubfm"), 4, 3, 0, 1], __th_4)
    __th_6 = cons([sym("cmp-i"), 4, 3], __th_5)
    __th_7 = cons([sym("bcond"), "ne", ".Lr5a_p4_slow"], __th_6)
    __th_8 = cons([sym("sub-r"), 5, 1, 2], __th_7)
    __th_9 = cons([sym("sub-i"), 7, 1, 1], __th_8)
    __th_10 = cons([sym("ldr-b"), 4, 7, 0], __th_9)
    __th_11 = cons([sym("add-r"), 7, 7, 2], __th_10)
    __th_12 = cons([sym("ldr-b"), 8, 7, 0], __th_11)
    __th_13 = cons([sym("orr-r-lsl"), 4, 4, 8, 8], __th_12)
    __th_14 = cons([sym("add-r"), 7, 7, 2], __th_13)
    __th_15 = cons([sym("ldr-b"), 8, 7, 0], __th_14)
    __th_16 = cons([sym("orr-r-lsl"), 4, 4, 8, 16], __th_15)
    __th_17 = cons([sym("add-r"), 7, 7, 2], __th_16)
    __th_18 = cons([sym("ldr-b"), 8, 7, 0], __th_17)
    __th_19 = cons([sym("orr-r-lsl"), 4, 4, 8, 24], __th_18)
    __th_20 = cons([sym("cbnz"), 0, ".Lr5a_p4_ftm"], __th_19)
    __th_21 = cons([sym("ldr-w"), 5, 5, 0], __th_20)
    __th_22 = cons([sym("orr-r-lsl"), 4, 4, 5, 32], __th_21)
    __th_23 = cons(xa_r4a_r2(2657550336, 0, 4), __th_22)
    __th_24 = cons(xa_r4a_r2(774912000, 0, 0), __th_23)
    __th_25 = cons([sym("v-umov-h"), 4, 0, 0], __th_24)
    __th_26 = cons([sym("add-i"), 4, 4, 4], __th_25)
    __th_27 = cons([sym("ubfm"), 4, 4, 3, 63], __th_26)
    __th_28 = cons([sym("orr-r-lsl"), 4, 4, 4, 8], __th_27)
    __th_29 = cons([sym("orr-r-lsl"), 4, 4, 4, 16], __th_28)
    __th_30 = xa_r5a_st4x4(True, __th_29)
    __th_31 = cons([sym("ret")], __th_30)
    __th_32 = cons([sym("lbl"), ".Lr5a_p4_ftm"], __th_31)
    __th_33 = cons([sym("sub-i"), 6, 5, 1], __th_32)
    __th_34 = cons([sym("ldr-b"), 6, 6, 0], __th_33)
    __th_35 = cons([sym("ldr-w"), 5, 5, 0], __th_34)
    __th_36 = xa_r5a_vp8_tm4(__th_35)
    __th_37 = cons([sym("ret")], __th_36)
    __th_38 = cons([sym("lbl"), ".Lr5a_p4_slow"], __th_37)
    __th_39 = cons([sym("sub-i"), 31, 31, 32], __th_38)
    __th_40 = cons([sym("ubfm"), 4, 3, 1, 1], __th_39)
    __th_41 = cons([sym("cbnz"), 4, ".Lr5a_p4_hl"], __th_40)
    __th_42 = cons([sym("movz"), 4, 33153, 0], __th_41)
    __th_43 = cons([sym("orr-r-lsl"), 4, 4, 4, 16], __th_42)
    __th_44 = cons([sym("str-w"), 4, 31, 0], __th_43)
    __th_45 = cons([sym("b"), ".Lr5a_p4_td"], __th_44)
    __th_46 = cons([sym("lbl"), ".Lr5a_p4_hl"], __th_45)
    __th_47 = cons([sym("sub-i"), 5, 1, 1], __th_46)
    __th_48 = cons([sym("ldr-b"), 6, 5, 0], __th_47)
    __th_49 = cons([sym("str-b"), 6, 31, 3], __th_48)
    __th_50 = cons([sym("add-r"), 5, 5, 2], __th_49)
    __th_51 = cons([sym("ldr-b"), 6, 5, 0], __th_50)
    __th_52 = cons([sym("str-b"), 6, 31, 2], __th_51)
    __th_53 = cons([sym("add-r"), 5, 5, 2], __th_52)
    __th_54 = cons([sym("ldr-b"), 6, 5, 0], __th_53)
    __th_55 = cons([sym("str-b"), 6, 31, 1], __th_54)
    __th_56 = cons([sym("add-r"), 5, 5, 2], __th_55)
    __th_57 = cons([sym("ldr-b"), 6, 5, 0], __th_56)
    __th_58 = cons([sym("str-b"), 6, 31, 0], __th_57)
    __th_59 = cons([sym("lbl"), ".Lr5a_p4_td"], __th_58)
    __th_60 = cons([sym("ubfm"), 4, 3, 0, 0], __th_59)
    __th_61 = cons([sym("cbnz"), 4, ".Lr5a_p4_ht"], __th_60)
    __th_62 = cons([sym("movz"), 4, 127, 0], __th_61)
    __th_63 = cons([sym("str-b"), 4, 31, 4], __th_62)
    __th_64 = cons([sym("orr-r-lsl"), 4, 4, 4, 8], __th_63)
    __th_65 = cons([sym("orr-r-lsl"), 4, 4, 4, 16], __th_64)
    __th_66 = cons([sym("stur-w"), 4, 31, 5], __th_65)
    __th_67 = cons([sym("stur-w"), 4, 31, 9], __th_66)
    __th_68 = cons([sym("b"), ".Lr5a_p4_go"], __th_67)
    __th_69 = cons([sym("lbl"), ".Lr5a_p4_ht"], __th_68)
    __th_70 = cons([sym("sub-r"), 5, 1, 2], __th_69)
    __th_71 = cons([sym("ldr-w"), 6, 5, 0], __th_70)
    __th_72 = cons([sym("stur-w"), 6, 31, 5], __th_71)
    __th_73 = cons([sym("movz"), 6, 129, 0], __th_72)
    __th_74 = cons([sym("ubfm"), 4, 3, 1, 1], __th_73)
    __th_75 = cons([sym("cbz"), 4, ".Lr5a_p4_ast"], __th_74)
    __th_76 = cons([sym("sub-i"), 7, 5, 1], __th_75)
    __th_77 = cons([sym("ldr-b"), 6, 7, 0], __th_76)
    __th_78 = cons([sym("lbl"), ".Lr5a_p4_ast"], __th_77)
    __th_79 = cons([sym("str-b"), 6, 31, 4], __th_78)
    __th_80 = cons([sym("ubfm"), 4, 3, 2, 2], __th_79)
    __th_81 = cons([sym("cbnz"), 4, ".Lr5a_p4_tr0"], __th_80)
    __th_82 = cons([sym("ubfm"), 4, 3, 3, 3], __th_81)
    __th_83 = cons([sym("cbnz"), 4, ".Lr5a_p4_tr1"], __th_82)
    __th_84 = cons([sym("movz"), 6, 127, 0], __th_83)
    __th_85 = cons([sym("orr-r-lsl"), 6, 6, 6, 8], __th_84)
    __th_86 = cons([sym("orr-r-lsl"), 6, 6, 6, 16], __th_85)
    __th_87 = cons([sym("stur-w"), 6, 31, 9], __th_86)
    __th_88 = cons([sym("b"), ".Lr5a_p4_go"], __th_87)
    __th_89 = cons([sym("lbl"), ".Lr5a_p4_tr1"], __th_88)
    __th_90 = cons([sym("ubfm"), 6, 3, 5, 6], __th_89)
    __th_91 = cons([sym("ubfm"), 6, 6, 62, 61], __th_90)
    __th_92 = cons([sym("mul"), 6, 6, 2], __th_91)
    __th_93 = cons([sym("sub-r"), 5, 5, 6], __th_92)
    __th_94 = cons([sym("ubfm"), 4, 3, 4, 4], __th_93)
    __th_95 = cons([sym("cbnz"), 4, ".Lr5a_p4_tr0"], __th_94)
    __th_96 = cons([sym("ldr-b"), 6, 5, 3], __th_95)
    __th_97 = cons([sym("orr-r-lsl"), 6, 6, 6, 8], __th_96)
    __th_98 = cons([sym("orr-r-lsl"), 6, 6, 6, 16], __th_97)
    __th_99 = cons([sym("stur-w"), 6, 31, 9], __th_98)
    __th_100 = cons([sym("b"), ".Lr5a_p4_go"], __th_99)
    __th_101 = cons([sym("lbl"), ".Lr5a_p4_tr0"], __th_100)
    __th_102 = cons([sym("ldr-w"), 6, 5, 4], __th_101)
    __th_103 = cons([sym("stur-w"), 6, 31, 9], __th_102)
    __th_104 = cons([sym("lbl"), ".Lr5a_p4_go"], __th_103)
    __th_105 = cons([sym("cbnz"), 0, ".Lr5a_p4_m1"], __th_104)
    __th_106 = cons([sym("ldr-w"), 4, 31, 0], __th_105)
    __th_107 = cons([sym("ldur-w"), 5, 31, 5], __th_106)
    __th_108 = cons([sym("orr-r-lsl"), 4, 4, 5, 32], __th_107)
    __th_109 = cons(xa_r4a_r2(2657550336, 0, 4), __th_108)
    __th_110 = cons(xa_r4a_r2(774912000, 0, 0), __th_109)
    __th_111 = cons([sym("v-umov-h"), 4, 0, 0], __th_110)
    __th_112 = cons([sym("add-i"), 4, 4, 4], __th_111)
    __th_113 = cons([sym("ubfm"), 4, 4, 3, 63], __th_112)
    __th_114 = cons([sym("orr-r-lsl"), 4, 4, 4, 8], __th_113)
    __th_115 = cons([sym("orr-r-lsl"), 4, 4, 4, 16], __th_114)
    __th_116 = xa_r5a_st4x4(True, __th_115)
    __th_117 = cons([sym("b"), ".Lr5a_p4_dn"], __th_116)
    __th_118 = cons([sym("lbl"), ".Lr5a_p4_m1"], __th_117)
    __th_119 = cons([sym("cmp-i"), 0, 1], __th_118)
    __th_120 = cons([sym("bcond"), "ne", ".Lr5a_p4_m2"], __th_119)
    __th_121 = cons([sym("ldr-w"), 4, 31, 0], __th_120)
    __th_122 = cons(xa_r4a_r2(1522534400, 4, 4), __th_121)
    __th_123 = cons([sym("ldur-w"), 5, 31, 5], __th_122)
    __th_124 = cons([sym("ldr-b"), 6, 31, 4], __th_123)
    __th_125 = xa_r5a_vp8_tm4(__th_124)
    return cons([sym("b"), ".Lr5a_p4_dn"], __th_125)

# Emit exact RFC 6386 4x4 VP8 intra predictor `.Lr5a_p4` part B: 100% BRANCHLESS ARMv8.0 NEON urhadd + tbl for ALL 8 modes 2..9!
# Uses only caller-saved v0..v5; replaces 130 lines of scalar GPR loops with 11 NEON ops + 128B inline tbl mask table!
# local
def xa_r5a_vp8_pred4x4_b(acc):
    __th_1 = acc
    __th_2 = cons([sym("lbl"), ".Lr5a_p4_m2"], __th_1)
    __th_3 = cons([sym("ldr-x"), 6, 31, 0], __th_2)
    __th_4 = cons([sym("ldr-x"), 7, 31, 8], __th_3)
    __th_5 = cons([sym("ldr-b"), 8, 31, 12], __th_4)
    __th_6 = cons([sym("ubfm"), 10, 6, 0, 7], __th_5)
    __th_7 = cons([sym("orr-r-lsl"), 10, 10, 6, 8], __th_6)
    __th_8 = cons([sym("ubfm"), 11, 6, 56, 63], __th_7)
    __th_9 = cons([sym("orr-r-lsl"), 11, 11, 7, 8], __th_8)
    __th_10 = cons([sym("ubfm"), 11, 11, 0, 47], __th_9)
    __th_11 = cons([sym("orr-r-lsl"), 11, 11, 8, 48], __th_10)
    __th_12 = cons([sym("raw-u32"), 2657550656], __th_11)
    __th_13 = cons([sym("raw-u32"), 1310203232], __th_12)
    __th_14 = cons([sym("raw-u32"), 1845495809], __th_13)
    __th_15 = cons([sym("raw-u32"), 1845497858], __th_14)
    __th_16 = cons([sym("raw-u32"), 1847661572], __th_15)
    __th_17 = cons([sym("raw-u32"), 1847729155], __th_16)
    __th_18 = cons([sym("raw-u32"), 1325458469], __th_17)
    __th_19 = cons([sym("raw-u32"), 1311054947], __th_18)
    __th_20 = cons([sym("raw-u32"), 1847727106], __th_19)
    __th_21 = cons([sym("raw-u32"), 1847821378], __th_20)
    __th_22 = cons([sym("raw-u32"), 1847661637], __th_21)
    __th_23 = cons([sym("movz"), 4, 9, 0], __th_22)
    __th_24 = cons([sym("cmp-i"), 0, 9], __th_23)
    __th_25 = cons([sym("csel"), 0, 4, 0, "hi"], __th_24)
    __th_26 = cons([sym("raw-u32"), 268436038], __th_25)
    __th_27 = cons([sym("sub-i"), 4, 0, 2], __th_26)
    __th_28 = cons([sym("add-r-lsl"), 6, 6, 4, 4], __th_27)
    __th_29 = cons([sym("ldr-q"), 3, 6, 0], __th_28)
    __th_30 = cons([sym("raw-u32"), 1308827776], __th_29)
    __th_31 = cons([sym("raw-u32"), 1309162502], __th_30)
    __th_32 = cons([sym("raw-u32"), 1310211079], __th_31)
    __th_33 = xa_r5a_st4x4(None, __th_32)
    __th_34 = cons([sym("lbl"), ".Lr5a_p4_dn"], __th_33)
    __th_35 = cons([sym("add-i"), 31, 31, 32], __th_34)
    __th_36 = cons([sym("ret")], __th_35)
    __th_37 = cons([sym("raw-u32"), 404166165], __th_36)
    __th_38 = cons([sym("raw-u32"), 404166165], __th_37)
    __th_39 = cons([sym("raw-u32"), 404166165], __th_38)
    __th_40 = cons([sym("raw-u32"), 404166165], __th_39)
    __th_41 = cons([sym("raw-u32"), 320017171], __th_40)
    __th_42 = cons([sym("raw-u32"), 303174162], __th_41)
    __th_43 = cons([sym("raw-u32"), 286331153], __th_42)
    __th_44 = cons([sym("raw-u32"), 269488144], __th_43)
    __th_45 = cons([sym("raw-u32"), 387323156], __th_44)
    __th_46 = cons([sym("raw-u32"), 370480147], __th_45)
    __th_47 = cons([sym("raw-u32"), 353637138], __th_46)
    __th_48 = cons([sym("raw-u32"), 336794129], __th_47)
    __th_49 = cons([sym("raw-u32"), 134678021], __th_48)
    __th_50 = cons([sym("raw-u32"), 387323156], __th_49)
    __th_51 = cons([sym("raw-u32"), 117835027], __th_50)
    __th_52 = cons([sym("raw-u32"), 370480146], __th_51)
    __th_53 = cons([sym("raw-u32"), 421009174], __th_52)
    __th_54 = cons([sym("raw-u32"), 437852183], __th_53)
    __th_55 = cons([sym("raw-u32"), 454695192], __th_54)
    __th_56 = cons([sym("raw-u32"), 471538201], __th_55)
    __th_57 = cons([sym("raw-u32"), 151521030], __th_56)
    __th_58 = cons([sym("raw-u32"), 421009174], __th_57)
    __th_59 = cons([sym("raw-u32"), 436799495], __th_58)
    __th_60 = cons([sym("raw-u32"), 454629399], __th_59)
    __th_61 = cons([sym("raw-u32"), 370480132], __th_60)
    __th_62 = cons([sym("raw-u32"), 335811331], __th_61)
    __th_63 = cons([sym("raw-u32"), 318968322], __th_62)
    __th_64 = cons([sym("raw-u32"), 302125313], __th_63)
    __th_65 = cons([sym("raw-u32"), 285348355], __th_64)
    __th_66 = cons([sym("raw-u32"), 268505346], __th_65)
    __th_67 = cons([sym("raw-u32"), 4097], __th_66)
    return cons([sym("raw-u32"), 0], __th_67)

# Emit zero-stack, zero-loop exact 32-bit NEON 4x4 WHT on [sp+160..191] -> y2_dc [sp+160..191] + nz check!
# local
def xa_r5a_vp8_wht(acc):
    __th_1 = acc
    __th_2 = cons([sym("ldr-q"), 0, 31, 160], __th_1)
    __th_3 = cons([sym("ldr-q"), 2, 31, 176], __th_2)
    __th_4 = cons(xa_r4a_r2(1326490624, 1, 0), __th_3)
    __th_5 = cons(xa_r4a_r2(252748800, 0, 0), __th_4)
    __th_6 = cons(xa_r4a_r2(1326490624, 3, 2), __th_5)
    __th_7 = cons(xa_r4a_r2(252748800, 2, 2), __th_6)
    __th_8 = cons([sym("v-add"), sym("s4"), 4, 0, 3], __th_7)
    __th_9 = cons([sym("v-sub"), sym("s4"), 5, 0, 3], __th_8)
    __th_10 = cons([sym("v-add"), sym("s4"), 6, 1, 2], __th_9)
    __th_11 = cons([sym("v-sub"), sym("s4"), 7, 1, 2], __th_10)
    __th_12 = cons([sym("v-add"), sym("s4"), 0, 4, 6], __th_11)
    __th_13 = cons([sym("v-add"), sym("s4"), 1, 5, 7], __th_12)
    __th_14 = cons([sym("v-sub"), sym("s4"), 2, 4, 6], __th_13)
    __th_15 = cons([sym("v-sub"), sym("s4"), 3, 5, 7], __th_14)
    __th_16 = xa_r5a_vp8_trn4(__th_15)
    __th_17 = cons([sym("movz"), 6, 3, 0], __th_16)
    __th_18 = cons([sym("v-dup-gpr"), sym("s4"), 4, 6], __th_17)
    __th_19 = cons([sym("v-add"), sym("s4"), 0, 0, 4], __th_18)
    __th_20 = cons([sym("v-add"), sym("s4"), 4, 0, 3], __th_19)
    __th_21 = cons([sym("v-sub"), sym("s4"), 5, 0, 3], __th_20)
    __th_22 = cons([sym("v-add"), sym("s4"), 6, 1, 2], __th_21)
    __th_23 = cons([sym("v-sub"), sym("s4"), 7, 1, 2], __th_22)
    __th_24 = cons([sym("v-add"), sym("s4"), 0, 4, 6], __th_23)
    __th_25 = cons([sym("v-sshr"), sym("s4"), 0, 0, 3], __th_24)
    __th_26 = cons([sym("v-add"), sym("s4"), 1, 5, 7], __th_25)
    __th_27 = cons([sym("v-sshr"), sym("s4"), 1, 1, 3], __th_26)
    __th_28 = cons([sym("v-sub"), sym("s4"), 2, 4, 6], __th_27)
    __th_29 = cons([sym("v-sshr"), sym("s4"), 2, 2, 3], __th_28)
    __th_30 = cons([sym("v-sub"), sym("s4"), 3, 5, 7], __th_29)
    __th_31 = cons([sym("v-sshr"), sym("s4"), 3, 3, 3], __th_30)
    __th_32 = xa_r5a_vp8_trn4(__th_31)
    __th_33 = cons(xa_r4a_r2(241248256, 0, 0), __th_32)
    __th_34 = cons(xa_r4a_r2(1314990080, 0, 1), __th_33)
    __th_35 = cons(xa_r4a_r2(241248256, 2, 2), __th_34)
    __th_36 = cons(xa_r4a_r2(1314990080, 2, 3), __th_35)
    __th_37 = cons([sym("str-q"), 0, 31, 160], __th_36)
    __th_38 = cons([sym("str-q"), 2, 31, 176], __th_37)
    __th_39 = cons([sym("v-orr"), sym("b16"), 0, 0, 2], __th_38)
    __th_40 = cons([sym("v-umov-d"), 0, 0, 0], __th_39)
    __th_41 = cons([sym("v-umov-d"), 1, 0, 1], __th_40)
    __th_42 = cons([sym("orr-r"), 0, 0, 1], __th_41)
    __th_43 = cons([sym("cbz"), 0, ".Lr5a_vf_ystart"], __th_42)
    __th_44 = cons([sym("movz"), 2, 2, 0], __th_43)
    return cons([sym("orr-r"), 17, 17, 2], __th_44)

# Emit per-MB recon phase `.Lr5a_vf_recon` for Lr5a_vp8_res (Y I16x16 or I4x4 + U + V pred & 4x4 IDCT!).
# Register-promoted across .Lr5a_psq/.Lr5a_p4/.Lr5a_vi_sub (all preserve x12..x17 & v24..v26!): x12=y_st, x13=y_ptr, x14=has_nz, x16=eobs, x17=coeffs!
# local
def xa_r5a_vp8_recon(acc):
    __th_1 = acc
    __th_2 = cons([sym("lbl"), ".Lr5a_vf_recon"], __th_1)
    __th_3 = cons([sym("ldr-x"), 12, 31, 48], __th_2)
    __th_4 = cons([sym("ldr-x"), 13, 31, 64], __th_3)
    __th_5 = cons([sym("ldr-x"), 14, 31, 104], __th_4)
    __th_6 = cons([sym("add-i"), 16, 31, 192], __th_5)
    __th_7 = cons([sym("add-i"), 17, 31, 256], __th_6)
    __th_8 = cons([sym("movz"), 4, 20091, 0], __th_7)
    __th_9 = cons([sym("v-dup-gpr"), sym("s4"), 24, 4], __th_8)
    __th_10 = cons([sym("movz"), 5, 35468, 0], __th_9)
    __th_11 = cons([sym("v-dup-gpr"), sym("s4"), 25, 5], __th_10)
    __th_12 = cons([sym("movz"), 6, 4, 0], __th_11)
    __th_13 = cons([sym("v-dup-gpr"), sym("s4"), 26, 6], __th_12)
    __th_14 = cons([sym("ldr-x"), 0, 31, 96], __th_13)
    __th_15 = cons([sym("cbnz"), 0, ".Lr5a_vf_rif"], __th_14)
    __th_16 = cons([sym("ldr-b"), 0, 21, 4], __th_15)
    __th_17 = cons([sym("mov-rr"), 1, 13], __th_16)
    __th_18 = cons([sym("mov-rr"), 2, 12], __th_17)
    __th_19 = cons([sym("movz"), 3, 16, 0], __th_18)
    __th_20 = cons([sym("ldr-x"), 4, 31, 32], __th_19)
    __th_21 = cons([sym("ldr-x"), 5, 31, 56], __th_20)
    __th_22 = cons([sym("cmp-i"), 5, 0], __th_21)
    __th_23 = cons([sym("cset"), 5, "ne"], __th_22)
    __th_24 = cons([sym("bl"), ".Lr5a_psq"], __th_23)
    __th_25 = cons([sym("ubfm"), 0, 14, 1, 1], __th_24)
    __th_26 = cons([sym("cbz"), 0, ".Lr5a_vf_ruv"], __th_25)
    __th_27 = cons([sym("add-i"), 15, 31, 160], __th_26)
    __th_28 = cons([sym("movz"), 27, 0, 0], __th_27)
    __th_29 = cons([sym("lbl"), ".Lr5a_vf_ryl"], __th_28)
    __th_30 = cons([sym("ldr-rb"), 3, 16, 27, 0], __th_29)
    __th_31 = cons([sym("add-r-lsl"), 0, 17, 27, 5], __th_30)
    __th_32 = cons([sym("ubfm"), 6, 14, 0, 0], __th_31)
    __th_33 = cons([sym("cbz"), 6, ".Lr5a_vf_ryny"], __th_32)
    __th_34 = cons([sym("add-r-lsl"), 7, 15, 27, 1], __th_33)
    __th_35 = cons([sym("ldr-h"), 8, 7, 0], __th_34)
    __th_36 = cons([sym("str-h"), 8, 0, 0], __th_35)
    __th_37 = cons([sym("cmp-i"), 3, 1], __th_36)
    __th_38 = cons([sym("bcond"), "gt", ".Lr5a_vf_rygo"], __th_37)
    __th_39 = cons([sym("cbz"), 8, ".Lr5a_vf_ryn"], __th_38)
    __th_40 = cons([sym("b"), ".Lr5a_vf_rygo"], __th_39)
    __th_41 = cons([sym("lbl"), ".Lr5a_vf_ryny"], __th_40)
    __th_42 = cons([sym("cmp-i"), 3, 1], __th_41)
    __th_43 = cons([sym("bcond"), "le", ".Lr5a_vf_ryn"], __th_42)
    __th_44 = cons([sym("str-h"), 31, 0, 0], __th_43)
    __th_45 = cons([sym("lbl"), ".Lr5a_vf_rygo"], __th_44)
    __th_46 = cons([sym("mov-rr"), 2, 12], __th_45)
    __th_47 = cons([sym("ubfm"), 6, 27, 2, 3], __th_46)
    __th_48 = cons([sym("ubfm"), 7, 27, 0, 1], __th_47)
    __th_49 = cons([sym("mul"), 6, 6, 12], __th_48)
    __th_50 = cons([sym("add-r-lsl"), 1, 13, 6, 2], __th_49)
    __th_51 = cons([sym("add-r-lsl"), 1, 1, 7, 2], __th_50)
    __th_52 = cons([sym("bl"), ".Lr5a_vi_sub"], __th_51)
    __th_53 = cons([sym("lbl"), ".Lr5a_vf_ryn"], __th_52)
    __th_54 = cons([sym("add-i"), 27, 27, 1], __th_53)
    __th_55 = cons([sym("cmp-i"), 27, 16], __th_54)
    __th_56 = cons([sym("bcond"), "lo", ".Lr5a_vf_ryl"], __th_55)
    __th_57 = cons([sym("b"), ".Lr5a_vf_ruv"], __th_56)
    __th_58 = cons([sym("lbl"), ".Lr5a_vf_rif"], __th_57)
    __th_59 = cons([sym("ldr-x"), 15, 31, 32], __th_58)
    __th_60 = cons([sym("ubfm"), 8, 15, 61, 60], __th_59)
    __th_61 = cons([sym("orr-r"), 15, 15, 8], __th_60)
    __th_62 = cons([sym("ldr-x"), 8, 31, 56], __th_61)
    __th_63 = cons([sym("cbz"), 8, ".Lr5a_vf_rfl"], __th_62)
    __th_64 = cons([sym("movz"), 9, 2, 0], __th_63)
    __th_65 = cons([sym("orr-r"), 15, 15, 9], __th_64)
    __th_66 = cons([sym("lbl"), ".Lr5a_vf_rfl"], __th_65)
    __th_67 = cons([sym("add-i"), 8, 8, 1], __th_66)
    __th_68 = cons([sym("ldr-x"), 9, 31, 40], __th_67)
    __th_69 = cons([sym("cmp-r"), 8, 9], __th_68)
    __th_70 = cons([sym("bcond"), "hs", ".Lr5a_vf_rfr"], __th_69)
    __th_71 = cons([sym("movz"), 9, 16, 0], __th_70)
    __th_72 = cons([sym("orr-r"), 15, 15, 9], __th_71)
    __th_73 = cons([sym("lbl"), ".Lr5a_vf_rfr"], __th_72)
    __th_74 = cons([sym("movz"), 27, 0, 0], __th_73)
    __th_75 = cons([sym("lbl"), ".Lr5a_vf_ril"], __th_74)
    __th_76 = cons([sym("ubfm"), 6, 27, 2, 3], __th_75)
    __th_77 = cons([sym("ubfm"), 7, 27, 0, 1], __th_76)
    __th_78 = cons([sym("orr-r-lsl"), 3, 15, 6, 5], __th_77)
    __th_79 = cons([sym("cbz"), 6, ".Lr5a_vf_rsy"], __th_78)
    __th_80 = cons([sym("movz"), 9, 1, 0], __th_79)
    __th_81 = cons([sym("orr-r"), 3, 3, 9], __th_80)
    __th_82 = cons([sym("lbl"), ".Lr5a_vf_rsy"], __th_81)
    __th_83 = cons([sym("cbz"), 7, ".Lr5a_vf_rsx"], __th_82)
    __th_84 = cons([sym("movz"), 9, 2, 0], __th_83)
    __th_85 = cons([sym("orr-r"), 3, 3, 9], __th_84)
    __th_86 = cons([sym("lbl"), ".Lr5a_vf_rsx"], __th_85)
    __th_87 = cons([sym("cmp-i"), 7, 3], __th_86)
    __th_88 = cons([sym("bcond"), "hs", ".Lr5a_vf_rst"], __th_87)
    __th_89 = cons([sym("movz"), 9, 4, 0], __th_88)
    __th_90 = cons([sym("orr-r"), 3, 3, 9], __th_89)
    __th_91 = cons([sym("lbl"), ".Lr5a_vf_rst"], __th_90)
    __th_92 = cons([sym("add-i"), 8, 21, 4], __th_91)
    __th_93 = cons([sym("ldr-rb"), 0, 8, 27, 0], __th_92)
    __th_94 = cons([sym("mov-rr"), 2, 12], __th_93)
    __th_95 = cons([sym("mul"), 8, 6, 12], __th_94)
    __th_96 = cons([sym("add-r-lsl"), 1, 13, 8, 2], __th_95)
    __th_97 = cons([sym("add-r-lsl"), 1, 1, 7, 2], __th_96)
    __th_98 = cons([sym("str-x"), 1, 31, 120], __th_97)
    __th_99 = cons([sym("bl"), ".Lr5a_p4"], __th_98)
    __th_100 = cons([sym("ubfm"), 8, 14, 1, 1], __th_99)
    __th_101 = cons([sym("cbz"), 8, ".Lr5a_vf_rin"], __th_100)
    __th_102 = cons([sym("ldr-rb"), 3, 16, 27, 0], __th_101)
    __th_103 = cons([sym("cbz"), 3, ".Lr5a_vf_rin"], __th_102)
    __th_104 = cons([sym("add-r-lsl"), 0, 17, 27, 5], __th_103)
    __th_105 = cons([sym("mov-rr"), 2, 12], __th_104)
    __th_106 = cons([sym("ldr-x"), 1, 31, 120], __th_105)
    __th_107 = cons([sym("bl"), ".Lr5a_vi_sub"], __th_106)
    __th_108 = cons([sym("lbl"), ".Lr5a_vf_rin"], __th_107)
    __th_109 = cons([sym("add-i"), 27, 27, 1], __th_108)
    __th_110 = cons([sym("cmp-i"), 27, 16], __th_109)
    __th_111 = cons([sym("bcond"), "lo", ".Lr5a_vf_ril"], __th_110)
    __th_112 = cons([sym("lbl"), ".Lr5a_vf_ruv"], __th_111)
    __th_113 = cons([sym("ubfm"), 12, 12, 1, 63], __th_112)
    __th_114 = cons([sym("ldr-x"), 13, 31, 72], __th_113)
    __th_115 = cons([sym("ldr-x"), 15, 31, 80], __th_114)
    __th_116 = cons([sym("ldr-b"), 0, 21, 3], __th_115)
    __th_117 = cons([sym("mov-rr"), 1, 13], __th_116)
    __th_118 = cons([sym("mov-rr"), 2, 12], __th_117)
    __th_119 = cons([sym("movz"), 3, 8, 0], __th_118)
    __th_120 = cons([sym("ldr-x"), 4, 31, 32], __th_119)
    __th_121 = cons([sym("ldr-x"), 5, 31, 56], __th_120)
    __th_122 = cons([sym("cmp-i"), 5, 0], __th_121)
    __th_123 = cons([sym("cset"), 5, "ne"], __th_122)
    __th_124 = cons([sym("bl"), ".Lr5a_psq"], __th_123)
    __th_125 = cons([sym("ldr-b"), 0, 21, 3], __th_124)
    __th_126 = cons([sym("mov-rr"), 1, 15], __th_125)
    __th_127 = cons([sym("mov-rr"), 2, 12], __th_126)
    __th_128 = cons([sym("movz"), 3, 8, 0], __th_127)
    __th_129 = cons([sym("ldr-x"), 4, 31, 32], __th_128)
    __th_130 = cons([sym("ldr-x"), 5, 31, 56], __th_129)
    __th_131 = cons([sym("cmp-i"), 5, 0], __th_130)
    __th_132 = cons([sym("cset"), 5, "ne"], __th_131)
    __th_133 = cons([sym("bl"), ".Lr5a_psq"], __th_132)
    __th_134 = cons([sym("ubfm"), 0, 14, 1, 1], __th_133)
    __th_135 = cons([sym("cbz"), 0, ".Lr5a_vf_mbdn"], __th_134)
    __th_136 = cons([sym("movz"), 27, 16, 0], __th_135)
    __th_137 = cons([sym("lbl"), ".Lr5a_vf_ruvl"], __th_136)
    __th_138 = cons([sym("ldr-rb"), 3, 16, 27, 0], __th_137)
    __th_139 = cons([sym("cbz"), 3, ".Lr5a_vf_ruvn"], __th_138)
    __th_140 = cons([sym("add-r-lsl"), 0, 17, 27, 5], __th_139)
    __th_141 = cons([sym("mov-rr"), 2, 12], __th_140)
    __th_142 = cons([sym("cmp-i"), 27, 20], __th_141)
    __th_143 = cons([sym("csel"), 1, 13, 15, "lo"], __th_142)
    __th_144 = cons([sym("ubfm"), 6, 27, 1, 1], __th_143)
    __th_145 = cons([sym("ubfm"), 7, 27, 0, 0], __th_144)
    __th_146 = cons([sym("mul"), 6, 6, 12], __th_145)
    __th_147 = cons([sym("add-r-lsl"), 1, 1, 6, 2], __th_146)
    __th_148 = cons([sym("add-r-lsl"), 1, 1, 7, 2], __th_147)
    __th_149 = cons([sym("bl"), ".Lr5a_vi_sub"], __th_148)
    __th_150 = cons([sym("lbl"), ".Lr5a_vf_ruvn"], __th_149)
    __th_151 = cons([sym("add-i"), 27, 27, 1], __th_150)
    __th_152 = cons([sym("cmp-i"), 27, 24], __th_151)
    __th_153 = cons([sym("bcond"), "lo", ".Lr5a_vf_ruvl"], __th_152)
    return cons([sym("b"), ".Lr5a_vf_mbdn"], __th_153)

# Emit register-promoted Y2 + 24-block Y/U/V decode body for `.Lr5a_vp8_res` (x27=bidx, x3=cptr, x17=has_nz|(first_k<<2)).
# local
def xa_r5a_vp8_mb_body(acc):
    __th_1 = acc
    __th_2 = cons([sym("lbl"), ".Lr5a_vf_emp"], __th_1)
    __th_3 = cons([sym("cmp-i"), 27, 24], __th_2)
    __th_4 = cons([sym("bcond"), "eq", ".Lr5a_vf_y2e"], __th_3)
    __th_5 = cons([sym("add-i"), 6, 31, 192], __th_4)
    __th_6 = cons([sym("str-rb"), 8, 6, 27, 0], __th_5)
    __th_7 = cons([sym("add-i"), 7, 31, 216], __th_6)
    __th_8 = cons([sym("str-rb"), 31, 7, 12, 0], __th_7)
    __th_9 = cons([sym("add-i"), 7, 31, 232], __th_8)
    __th_10 = cons([sym("str-rb"), 31, 7, 13, 0], __th_9)
    __th_11 = cons([sym("add-i"), 27, 27, 1], __th_10)
    __th_12 = cons([sym("add-i"), 3, 3, 32], __th_11)
    __th_13 = cons([sym("b"), ".Lr5a_vf_blp"], __th_12)
    __th_14 = cons([sym("lbl"), ".Lr5a_vf_y2e"], __th_13)
    __th_15 = cons([sym("str-b"), 31, 31, 224], __th_14)
    __th_16 = cons([sym("str-b"), 31, 31, 240], __th_15)
    __th_17 = cons([sym("b"), ".Lr5a_vf_ystart"], __th_16)
    __th_18 = cons([sym("lbl"), ".Lr5a_vf_bret"], __th_17)
    __th_19 = cons([sym("cmp-i"), 27, 24], __th_18)
    __th_20 = cons([sym("bcond"), "ne", ".Lr5a_vf_fyuv"], __th_19)
    __th_21 = cons([sym("movz"), 6, 11, 0], __th_20)
    __th_22 = cons([sym("str-b"), 6, 31, 224], __th_21)
    __th_23 = cons([sym("str-b"), 6, 31, 240], __th_22)
    __th_24 = cons([sym("movz"), 17, 1, 0], __th_23)
    __th_25 = xa_r5a_vp8_wht(__th_24)
    __th_26 = cons([sym("lbl"), ".Lr5a_vf_ystart"], __th_25)
    __th_27 = cons([sym("ldr-x"), 6, 31, 88], __th_26)
    __th_28 = cons([sym("ldr-x"), 7, 31, 96], __th_27)
    __th_29 = cons([sym("mov-rr"), 10, 20], __th_28)
    __th_30 = cons([sym("cbnz"), 7, ".Lr5a_vf_ysi4"], __th_29)
    __th_31 = cons([sym("add-i"), 17, 17, 4], __th_30)
    __th_32 = cons([sym("b"), ".Lr5a_vf_ysa"], __th_31)
    __th_33 = cons([sym("lbl"), ".Lr5a_vf_ysi4"], __th_32)
    __th_34 = cons([sym("add-i"), 10, 20, 792], __th_33)
    __th_35 = cons([sym("lbl"), ".Lr5a_vf_ysa"], __th_34)
    __th_36 = cons([sym("ldr-h"), 4, 6, 0], __th_35)
    __th_37 = cons([sym("ldr-h"), 5, 6, 2], __th_36)
    __th_38 = cons([sym("movz"), 27, 0, 0], __th_37)
    __th_39 = cons([sym("add-i"), 3, 31, 256], __th_38)
    __th_40 = cons([sym("lbl"), ".Lr5a_vf_blp"], __th_39)
    __th_41 = cons([sym("cmp-i"), 27, 24], __th_40)
    __th_42 = cons([sym("bcond"), "hs", ".Lr5a_vf_rdone"], __th_41)
    __th_43 = cons([sym("cmp-i"), 27, 16], __th_42)
    __th_44 = cons([sym("bcond"), "ne", ".Lr5a_vf_bctx"], __th_43)
    __th_45 = cons([sym("ldr-x"), 6, 31, 88], __th_44)
    __th_46 = cons([sym("ubfm"), 17, 17, 0, 1], __th_45)
    __th_47 = cons([sym("add-i"), 10, 20, 528], __th_46)
    __th_48 = cons([sym("ldr-h"), 4, 6, 8], __th_47)
    __th_49 = cons([sym("ldr-h"), 5, 6, 10], __th_48)
    __th_50 = cons([sym("lbl"), ".Lr5a_vf_bctx"], __th_49)
    __th_51 = cons([sym("add-i"), 6, 15, 16], __th_50)
    __th_52 = cons([sym("ldr-rb"), 6, 6, 27, 0], __th_51)
    __th_53 = cons([sym("ubfm"), 12, 6, 0, 3], __th_52)
    __th_54 = cons([sym("add-i"), 7, 31, 216], __th_53)
    __th_55 = cons([sym("ldr-rb"), 9, 7, 12, 0], __th_54)
    __th_56 = cons([sym("ubfm"), 13, 6, 4, 7], __th_55)
    __th_57 = cons([sym("add-i"), 7, 31, 232], __th_56)
    __th_58 = cons([sym("ldr-rb"), 7, 7, 13, 0], __th_57)
    __th_59 = cons([sym("add-r"), 9, 9, 7], __th_58)
    __th_60 = cons([sym("ubfm"), 8, 17, 2, 2], __th_59)
    __th_61 = cons([sym("b"), ".Lr5a_vf_dec"], __th_60)
    __th_62 = cons([sym("lbl"), ".Lr5a_vf_rdone"], __th_61)
    __th_63 = cons([sym("ubfm"), 17, 17, 0, 1], __th_62)
    __th_64 = cons([sym("str-x"), 17, 31, 104], __th_63)
    __th_65 = cons([sym("b"), ".Lr5a_vf_recon"], __th_64)
    __th_66 = cons([sym("lbl"), ".Lr5a_vf_fyuv"], __th_65)
    __th_67 = cons([sym("add-i"), 6, 31, 192], __th_66)
    __th_68 = cons([sym("str-rb"), 8, 6, 27, 0], __th_67)
    __th_69 = cons([sym("ubfm"), 7, 17, 2, 2], __th_68)
    __th_70 = cons([sym("movz"), 11, 0, 0], __th_69)
    __th_71 = cons([sym("cmp-r"), 8, 7], __th_70)
    __th_72 = cons([sym("bcond"), "le", ".Lr5a_vf_fn0"], __th_71)
    __th_73 = cons([sym("movz"), 11, 11, 0], __th_72)
    __th_74 = cons([sym("cmp-i"), 8, 1], __th_73)
    __th_75 = cons([sym("bcond"), "gt", ".Lr5a_vf_fshz"], __th_74)
    __th_76 = cons([sym("ldr-h"), 6, 3, 0], __th_75)
    __th_77 = cons([sym("cbz"), 6, ".Lr5a_vf_fn0"], __th_76)
    __th_78 = cons([sym("lbl"), ".Lr5a_vf_fshz"], __th_77)
    __th_79 = cons([sym("movz"), 6, 2, 0], __th_78)
    __th_80 = cons([sym("orr-r"), 17, 17, 6], __th_79)
    __th_81 = cons([sym("lbl"), ".Lr5a_vf_fn0"], __th_80)
    __th_82 = cons([sym("add-i"), 6, 15, 16], __th_81)
    __th_83 = cons([sym("ldr-rb"), 6, 6, 27, 0], __th_82)
    __th_84 = cons([sym("ubfm"), 1, 6, 0, 3], __th_83)
    __th_85 = cons([sym("add-i"), 7, 31, 216], __th_84)
    __th_86 = cons([sym("str-rb"), 11, 7, 1, 0], __th_85)
    __th_87 = cons([sym("ubfm"), 1, 6, 4, 7], __th_86)
    __th_88 = cons([sym("add-i"), 7, 31, 232], __th_87)
    __th_89 = cons([sym("str-rb"), 11, 7, 1, 0], __th_88)
    __th_90 = cons([sym("add-i"), 27, 27, 1], __th_89)
    __th_91 = cons([sym("add-i"), 3, 3, 32], __th_90)
    return cons([sym("b"), ".Lr5a_vf_blp"], __th_91)

# Emit AArch64 fused whole-row VP8 decoder `.Lr5a_vp8_res` (`rt_r5_vp8_lpf_hw` bits16..19 == 1, flt=20 mode=0).
# Enables Alien's 3-slot L1/L2-hot streaming VP8 pipeline natively on Android ARM64 & Apple Silicon!
def xa_r5a_vp8_res_onto(acc):
    __th_1 = acc
    __th_2 = cons([sym("lbl"), ".Lr5a_vp8_res"], __th_1)
    __th_3 = cons([sym("sub-i"), 31, 31, 1216], __th_2)
    __th_4 = xa_r5a_lpf16_sp_regs(sym("str-x"), 19, 27, 1136, __th_3)
    __th_5 = cons([sym("str-x"), 30, 31, 1208], __th_4)
    __th_6 = cons([sym("mov-rr"), 19, 1], __th_5)
    __th_7 = cons([sym("mov-rr"), 20, 3], __th_6)
    __th_8 = cons([sym("str-x"), 2, 31, 0], __th_7)
    __th_9 = cons([sym("str-x"), 1, 31, 8], __th_8)
    __th_10 = cons([sym("ubfm"), 6, 0, 20, 20], __th_9)
    __th_11 = cons([sym("str-x"), 6, 31, 32], __th_10)
    __th_12 = cons([sym("ubfm"), 7, 0, 21, 31], __th_11)
    __th_13 = cons([sym("str-x"), 7, 31, 40], __th_12)
    __th_14 = cons([sym("ubfm"), 0, 0, 32, 63], __th_13)
    __th_15 = cons([sym("add-r"), 22, 2, 0], __th_14)
    __th_16 = cons([sym("sub-i"), 22, 22, 4], __th_15)
    __th_17 = cons([sym("ubfm"), 8, 7, 60, 59], __th_16)
    __th_18 = cons([sym("str-x"), 8, 31, 48], __th_17)
    __th_19 = cons([sym("add-r-lsl"), 9, 8, 8, 3], __th_18)
    __th_20 = cons([sym("ubfm"), 9, 9, 61, 60], __th_19)
    __th_21 = cons([sym("add-r"), 9, 19, 9], __th_20)
    __th_22 = cons([sym("str-x"), 9, 31, 16], __th_21)
    __th_23 = cons([sym("ubfm"), 10, 7, 63, 62], __th_22)
    __th_24 = cons([sym("add-i"), 10, 10, 103], __th_23)
    __th_25 = cons([sym("ubfm"), 10, 10, 3, 63], __th_24)
    __th_26 = cons([sym("ubfm"), 10, 10, 61, 60], __th_25)
    __th_27 = cons([sym("add-r"), 10, 9, 10], __th_26)
    __th_28 = cons([sym("str-x"), 10, 31, 24], __th_27)
    __th_29 = cons([sym("ldr-x"), 23, 9, 0], __th_28)
    __th_30 = cons([sym("add-r"), 23, 23, 2], __th_29)
    __th_31 = cons([sym("ldr-x"), 24, 9, 8], __th_30)
    __th_32 = cons([sym("ldr-x"), 25, 9, 16], __th_31)
    __th_33 = cons([sym("sub-i"), 25, 25, 1], __th_32)
    __th_34 = cons([sym("ldr-x"), 26, 9, 24], __th_33)
    __th_35 = cons([sym("movn"), 1, 6, 0], __th_34)
    __th_36 = cons([sym("cmp-r"), 26, 1], __th_35)
    __th_37 = cons([sym("bcond"), "ge", ".Lr5a_vf_shi"], __th_36)
    __th_38 = cons([sym("movz"), 24, 0, 0], __th_37)
    __th_39 = cons([sym("b"), ".Lr5a_vf_shd"], __th_38)
    __th_40 = cons([sym("lbl"), ".Lr5a_vf_shi"], __th_39)
    __th_41 = cons([sym("movz"), 1, 56, 0], __th_40)
    __th_42 = cons([sym("sub-r"), 1, 1, 26], __th_41)
    __th_43 = cons([sym("lslv"), 24, 24, 1], __th_42)
    __th_44 = cons([sym("lbl"), ".Lr5a_vf_shd"], __th_43)
    __th_45 = cons([sym("str-x"), 31, 31, 56], __th_44)
    __th_46 = cons([sym("str-x"), 31, 31, 232], __th_45)
    __th_47 = cons([sym("str-x"), 31, 31, 240], __th_46)
    __th_48 = cons([sym("lbl"), ".Lr5a_vf_mlp"], __th_47)
    __th_49 = cons([sym("ldr-x"), 0, 31, 56], __th_48)
    __th_50 = cons([sym("ldr-x"), 1, 31, 40], __th_49)
    __th_51 = cons([sym("cmp-r"), 0, 1], __th_50)
    __th_52 = cons([sym("bcond"), "hs", ".Lr5a_vf_ok"], __th_51)
    __th_53 = cons([sym("str-x"), 23, 31, 1088], __th_52)
    __th_54 = cons([sym("str-x"), 24, 31, 1096], __th_53)
    __th_55 = cons([sym("str-x"), 25, 31, 1104], __th_54)
    __th_56 = cons([sym("str-x"), 26, 31, 1112], __th_55)
    __th_57 = cons([sym("ldr-x"), 6, 31, 232], __th_56)
    __th_58 = cons([sym("str-x"), 6, 31, 1120], __th_57)
    __th_59 = cons([sym("ldr-b"), 6, 31, 240], __th_58)
    __th_60 = cons([sym("str-x"), 6, 31, 1128], __th_59)
    __th_61 = cons([sym("add-r-lsl"), 21, 0, 0, 2], __th_60)
    __th_62 = cons([sym("add-r-lsl"), 21, 20, 21, 2], __th_61)
    __th_63 = cons([sym("add-i"), 21, 21, 1456], __th_62)
    __th_64 = cons([sym("ldr-x"), 7, 31, 48], __th_63)
    __th_65 = cons([sym("ubfm"), 8, 7, 59, 58], __th_64)
    __th_66 = cons([sym("add-r-lsl"), 8, 8, 0, 4], __th_65)
    __th_67 = cons([sym("add-r"), 8, 8, 19], __th_66)
    __th_68 = cons([sym("str-x"), 8, 31, 64], __th_67)
    __th_69 = cons([sym("ubfm"), 8, 7, 58, 57], __th_68)
    __th_70 = cons([sym("ubfm"), 9, 7, 61, 60], __th_69)
    __th_71 = cons([sym("sub-r"), 8, 8, 9], __th_70)
    __th_72 = cons([sym("add-r-lsl"), 8, 8, 0, 3], __th_71)
    __th_73 = cons([sym("add-r"), 8, 8, 19], __th_72)
    __th_74 = cons([sym("str-x"), 8, 31, 72], __th_73)
    __th_75 = cons([sym("ubfm"), 8, 7, 58, 57], __th_74)
    __th_76 = cons([sym("ubfm"), 9, 7, 62, 61], __th_75)
    __th_77 = cons([sym("add-r"), 8, 8, 9], __th_76)
    __th_78 = cons([sym("add-r-lsl"), 8, 8, 0, 3], __th_77)
    __th_79 = cons([sym("add-r"), 8, 8, 19], __th_78)
    __th_80 = cons([sym("str-x"), 8, 31, 80], __th_79)
    __th_81 = cons([sym("ldr-x"), 11, 31, 16], __th_80)
    __th_82 = cons([sym("add-i"), 11, 11, 96], __th_81)
    __th_83 = cons([sym("add-r-lsl"), 11, 11, 0, 1], __th_82)
    __th_84 = cons([sym("ldr-h"), 7, 11, 0], __th_83)
    __th_85 = cons([sym("cbnz"), 7, ".Lr5a_vf_ntu"], __th_84)
    __th_86 = cons([sym("str-x"), 31, 31, 216], __th_85)
    __th_87 = cons([sym("str-b"), 31, 31, 224], __th_86)
    __th_88 = cons([sym("b"), ".Lr5a_vf_ntdn"], __th_87)
    __th_89 = cons([sym("lbl"), ".Lr5a_vf_ntu"], __th_88)
    __th_90 = cons([sym("v-dup-gpr"), sym("b8"), 0, 7], __th_89)
    __th_91 = cons([sym("movz"), 8, 513, 0], __th_90)
    __th_92 = cons([sym("movk"), 8, 2052, 1], __th_91)
    __th_93 = cons([sym("movk"), 8, 8208, 2], __th_92)
    __th_94 = cons([sym("movk"), 8, 32832, 3], __th_93)
    __th_95 = cons(xa_r4a_r2(2657550336, 1, 8), __th_94)
    __th_96 = cons([sym("v-and"), sym("b8"), 0, 0, 1], __th_95)
    __th_97 = cons([sym("v-cmeq"), sym("b8"), 0, 0, 1], __th_96)
    __th_98 = cons([sym("movz"), 6, 11, 0], __th_97)
    __th_99 = cons([sym("v-dup-gpr"), sym("b8"), 2, 6], __th_98)
    __th_100 = cons([sym("v-and"), sym("b8"), 0, 0, 2], __th_99)
    __th_101 = cons([sym("str-d"), 0, 31, 216], __th_100)
    __th_102 = cons([sym("ubfm"), 8, 7, 8, 8], __th_101)
    __th_103 = cons([sym("mul"), 8, 8, 6], __th_102)
    __th_104 = cons([sym("str-b"), 8, 31, 224], __th_103)
    __th_105 = cons([sym("lbl"), ".Lr5a_vf_ntdn"], __th_104)
    __th_106 = cons([sym("ldr-b"), 0, 21, 2], __th_105)
    __th_107 = cons([sym("str-x"), 0, 31, 96], __th_106)
    __th_108 = cons([sym("str-x"), 31, 31, 104], __th_107)
    __th_109 = cons([sym("ldr-b"), 1, 21, 1], __th_108)
    __th_110 = cons([sym("cbz"), 1, ".Lr5a_vf_nosk"], __th_109)
    __th_111 = cons([sym("str-x"), 31, 31, 216], __th_110)
    __th_112 = cons([sym("str-x"), 31, 31, 232], __th_111)
    __th_113 = cons([sym("cbnz"), 0, ".Lr5a_vf_recon"], __th_112)
    __th_114 = cons([sym("str-b"), 31, 31, 224], __th_113)
    __th_115 = cons([sym("str-b"), 31, 31, 240], __th_114)
    __th_116 = cons([sym("b"), ".Lr5a_vf_recon"], __th_115)
    __th_117 = cons([sym("lbl"), ".Lr5a_vf_nosk"], __th_116)
    __th_118 = cons([sym("add-i"), 15, 20, 1328], __th_117)
    __th_119 = cons([sym("add-i"), 16, 20, 1312], __th_118)
    __th_120 = cons([sym("movz"), 17, 0, 0], __th_119)
    __th_121 = cons([sym("ldr-b"), 0, 21, 0], __th_120)
    __th_122 = cons([sym("ubfm"), 0, 0, 0, 1], __th_121)
    __th_123 = cons([sym("add-r-lsl"), 1, 0, 0, 1], __th_122)
    __th_124 = cons([sym("ubfm"), 1, 1, 62, 61], __th_123)
    __th_125 = cons([sym("add-r"), 1, 20, 1], __th_124)
    __th_126 = cons([sym("add-i"), 1, 1, 1408], __th_125)
    __th_127 = cons([sym("str-x"), 1, 31, 88], __th_126)
    __th_128 = cons([sym("ldr-x"), 0, 31, 96], __th_127)
    __th_129 = cons([sym("cbnz"), 0, ".Lr5a_vf_ystart"], __th_128)
    __th_130 = cons([sym("movz"), 27, 24, 0], __th_129)
    __th_131 = cons([sym("movz"), 8, 0, 0], __th_130)
    __th_132 = cons([sym("add-i"), 10, 20, 264], __th_131)
    __th_133 = cons([sym("add-i"), 3, 31, 160], __th_132)
    __th_134 = cons([sym("ldr-h"), 4, 1, 4], __th_133)
    __th_135 = cons([sym("ldr-h"), 5, 1, 6], __th_134)
    __th_136 = cons([sym("ldr-b"), 9, 31, 224], __th_135)
    __th_137 = cons([sym("ldr-b"), 2, 31, 240], __th_136)
    __th_138 = cons([sym("add-r"), 9, 9, 2], __th_137)
    __th_139 = cons([sym("b"), ".Lr5a_vf_dec"], __th_138)
    __th_140 = xa_r5a_vp8_mb_body(__th_139)
    __th_141 = cons([sym("lbl"), ".Lr5a_vf_mbdn"], __th_140)
    __th_142 = cons([sym("ldr-d"), 0, 31, 216], __th_141)
    __th_143 = cons([sym("v-movi0"), 2], __th_142)
    __th_144 = cons([sym("v-cmeq"), sym("b8"), 0, 0, 2], __th_143)
    __th_145 = cons([sym("movz"), 8, 513, 0], __th_144)
    __th_146 = cons([sym("movk"), 8, 2052, 1], __th_145)
    __th_147 = cons([sym("movk"), 8, 8208, 2], __th_146)
    __th_148 = cons([sym("movk"), 8, 32832, 3], __th_147)
    __th_149 = cons(xa_r4a_r2(2657550336, 1, 8), __th_148)
    __th_150 = cons([sym("v-and"), sym("b8"), 0, 0, 1], __th_149)
    __th_151 = cons([sym("v-eor"), sym("b8"), 0, 0, 1], __th_150)
    __th_152 = cons([sym("addv-8b"), 0, 0], __th_151)
    __th_153 = cons([sym("v-umov-b"), 7, 0, 0], __th_152)
    __th_154 = cons([sym("ldr-b"), 8, 31, 224], __th_153)
    __th_155 = cons([sym("cmp-i"), 8, 0], __th_154)
    __th_156 = cons([sym("cset"), 8, "ne"], __th_155)
    __th_157 = cons([sym("orr-r-lsl"), 7, 7, 8, 8], __th_156)
    __th_158 = cons([sym("ldr-x"), 0, 31, 56], __th_157)
    __th_159 = cons([sym("ldr-x"), 11, 31, 16], __th_158)
    __th_160 = cons([sym("add-i"), 11, 11, 96], __th_159)
    __th_161 = cons([sym("add-r-lsl"), 11, 11, 0, 1], __th_160)
    __th_162 = cons([sym("str-h"), 7, 11, 0], __th_161)
    __th_163 = cons([sym("ldr-b"), 2, 21, 0], __th_162)
    __th_164 = cons([sym("ubfm"), 2, 2, 0, 1], __th_163)
    __th_165 = cons([sym("ldr-x"), 6, 31, 96], __th_164)
    __th_166 = cons([sym("add-r-lsl"), 2, 6, 2, 1], __th_165)
    __th_167 = cons([sym("ldr-x"), 11, 31, 16], __th_166)
    __th_168 = cons([sym("add-i"), 11, 11, 64], __th_167)
    __th_169 = cons([sym("ldr-rw"), 2, 11, 2, 1], __th_168)
    __th_170 = cons([sym("cbnz"), 6, ".Lr5a_vf_lfst"], __th_169)
    __th_171 = cons([sym("ldr-b"), 7, 21, 1], __th_170)
    __th_172 = cons([sym("cbnz"), 7, ".Lr5a_vf_lfsk"], __th_171)
    __th_173 = cons([sym("ldr-x"), 7, 31, 104], __th_172)
    __th_174 = cons([sym("ubfm"), 7, 7, 1, 1], __th_173)
    __th_175 = cons([sym("cbnz"), 7, ".Lr5a_vf_lfst"], __th_174)
    __th_176 = cons([sym("lbl"), ".Lr5a_vf_lfsk"], __th_175)
    __th_177 = cons([sym("movz"), 7, 256, 1], __th_176)
    __th_178 = cons([sym("orr-r"), 2, 2, 7], __th_177)
    __th_179 = cons([sym("lbl"), ".Lr5a_vf_lfst"], __th_178)
    __th_180 = cons([sym("ldr-x"), 11, 31, 24], __th_179)
    __th_181 = cons([sym("str-rw"), 2, 11, 0, 1], __th_180)
    __th_182 = cons([sym("add-i"), 0, 0, 1], __th_181)
    __th_183 = cons([sym("str-x"), 0, 31, 56], __th_182)
    __th_184 = cons([sym("b"), ".Lr5a_vf_mlp"], __th_183)
    __th_185 = cons([sym("lbl"), ".Lr5a_vf_eof"], __th_184)
    __th_186 = cons([sym("ldr-x"), 23, 31, 1088], __th_185)
    __th_187 = cons([sym("ldr-x"), 24, 31, 1096], __th_186)
    __th_188 = cons([sym("ldr-x"), 25, 31, 1104], __th_187)
    __th_189 = cons([sym("ldr-x"), 26, 31, 1112], __th_188)
    __th_190 = cons([sym("ldr-x"), 6, 31, 1120], __th_189)
    __th_191 = cons([sym("str-x"), 6, 31, 232], __th_190)
    __th_192 = cons([sym("ldr-x"), 6, 31, 1128], __th_191)
    __th_193 = cons([sym("str-b"), 6, 31, 240], __th_192)
    __th_194 = cons([sym("movz"), 7, 2, 0], __th_193)
    __th_195 = cons([sym("b"), ".Lr5a_vf_fin"], __th_194)
    __th_196 = cons([sym("lbl"), ".Lr5a_vf_ok"], __th_195)
    __th_197 = cons([sym("movz"), 7, 1, 0], __th_196)
    __th_198 = cons([sym("lbl"), ".Lr5a_vf_fin"], __th_197)
    __th_199 = cons([sym("cmp-i"), 26, 52], __th_198)
    __th_200 = cons([sym("bcond"), "le", ".Lr5a_vf_fok"], __th_199)
    __th_201 = cons([sym("ldr-x"), 2, 31, 0], __th_200)
    __th_202 = cons([sym("cmp-r"), 23, 2], __th_201)
    __th_203 = cons([sym("bcond"), "ls", ".Lr5a_vf_fok"], __th_202)
    __th_204 = cons([sym("sub-i"), 26, 26, 8], __th_203)
    __th_205 = cons([sym("sub-i"), 23, 23, 1], __th_204)
    __th_206 = cons([sym("lbl"), ".Lr5a_vf_fok"], __th_205)
    __th_207 = cons([sym("movn"), 1, 6, 0], __th_206)
    __th_208 = cons([sym("cmp-r"), 26, 1], __th_207)
    __th_209 = cons([sym("bcond"), "ge", ".Lr5a_vf_sho"], __th_208)
    __th_210 = cons([sym("movz"), 24, 0, 0], __th_209)
    __th_211 = cons([sym("b"), ".Lr5a_vf_shod"], __th_210)
    __th_212 = cons([sym("lbl"), ".Lr5a_vf_sho"], __th_211)
    __th_213 = cons([sym("movz"), 1, 56, 0], __th_212)
    __th_214 = cons([sym("sub-r"), 1, 1, 26], __th_213)
    __th_215 = cons([sym("lsrv"), 24, 24, 1], __th_214)
    __th_216 = cons([sym("lbl"), ".Lr5a_vf_shod"], __th_215)
    __th_217 = cons([sym("movz"), 6, 0, 0], __th_216)
    __th_218 = cons([sym("movz"), 1, 0, 0], __th_217)
    __th_219 = cons([sym("add-i"), 8, 31, 232], __th_218)
    __th_220 = cons([sym("lbl"), ".Lr5a_vf_pkl"], __th_219)
    __th_221 = cons([sym("ldr-rb"), 9, 8, 1, 0], __th_220)
    __th_222 = cons([sym("cbz"), 9, ".Lr5a_vf_pkl0"], __th_221)
    __th_223 = cons([sym("movz"), 10, 1, 0], __th_222)
    __th_224 = cons([sym("lslv"), 10, 10, 1], __th_223)
    __th_225 = cons([sym("orr-r"), 6, 6, 10], __th_224)
    __th_226 = cons([sym("lbl"), ".Lr5a_vf_pkl0"], __th_225)
    __th_227 = cons([sym("add-i"), 1, 1, 1], __th_226)
    __th_228 = cons([sym("cmp-i"), 1, 9], __th_227)
    __th_229 = cons([sym("bcond"), "lo", ".Lr5a_vf_pkl"], __th_228)
    __th_230 = cons([sym("ldr-x"), 11, 31, 16], __th_229)
    __th_231 = cons([sym("ldr-x"), 2, 31, 0], __th_230)
    __th_232 = cons([sym("sub-r"), 23, 23, 2], __th_231)
    __th_233 = cons([sym("add-i"), 25, 25, 1], __th_232)
    __th_234 = cons([sym("str-x"), 23, 11, 0], __th_233)
    __th_235 = cons([sym("str-x"), 24, 11, 8], __th_234)
    __th_236 = cons([sym("str-x"), 25, 11, 16], __th_235)
    __th_237 = cons([sym("str-x"), 26, 11, 24], __th_236)
    __th_238 = cons([sym("ldr-x"), 0, 31, 56], __th_237)
    __th_239 = cons([sym("str-x"), 0, 11, 40], __th_238)
    __th_240 = cons([sym("str-x"), 6, 11, 48], __th_239)
    __th_241 = cons([sym("str-x"), 7, 11, 56], __th_240)
    __th_242 = xa_r5a_lpf16_sp_regs(sym("ldr-x"), 19, 27, 1136, __th_241)
    __th_243 = cons([sym("ldr-x"), 30, 31, 1208], __th_242)
    __th_244 = cons([sym("add-i"), 31, 31, 1216], __th_243)
    __th_245 = cons([sym("movz"), 0, 1, 0], __th_244)
    __th_246 = cons([sym("b"), ".Lr5l_exit"], __th_245)
    __th_247 = xa_r5a_vp8_dec_blk(__th_246)
    __th_248 = xa_r5a_vp8_recon(__th_247)
    __th_249 = xa_r5a_vp8_idct_one(__th_248)
    __th_250 = xa_r5a_vp8_pred_sq(__th_249)
    __th_251 = xa_r5a_vp8_pred4x4_a(__th_250)
    return xa_r5a_vp8_pred4x4_b(__th_251)

