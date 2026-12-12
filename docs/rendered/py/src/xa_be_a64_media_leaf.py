# [Alien pure view (python) | 50 fns, 0 structs | 0 effectful]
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
# local
def xa_r4a_r3(base, rd, rn, rm):
    return [sym("raw-u32"), (base | (al_wrap((rm << 16)) | (al_wrap((rn << 5)) | rd)))]

# Encode a 2-register ARMv8 instruction word `(base | rn<<5 | rd)` as `(raw-u32 w)`.
# local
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
    return reverse(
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
        )([[sym("lbl"), lbl]])
    )

# Emit `rt_r4_deinterleave_hw(x0=dst, x1=dstr, x2=src, x3=ch, x4=cnt16, x5=mode) -> x0=0`.
# Native ARMv8 NEON `ld2`/`ld3`/`ld4` 16 pixels/iter.
# local
def xa_r4a_deinterleave_ir(lbl):
    return reverse(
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
        )([[sym("lbl"), lbl]])
    )

# Emit `rt_r4_interleave_hw(x0=dst, x1=src, x2=sstr, x3=ch, x4=cnt16, x5=mode) -> x0=0`.
# Native ARMv8 NEON `st2`/`st3`/`st4` 16 pixels/iter.
# local
def xa_r4a_interleave_ir(lbl):
    return reverse(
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
        )([[sym("lbl"), lbl]])
    )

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

# Emit `rt_r4_macc_u8_hw(x0=dst, x1=ptrs, x2=spec, x3=cnt16, x4=mode) -> x0=0`.
# Unified 32-bit NEON `mla.4s` handling all |c_k| <= 65535 and all st_k in {0,1,2,3,4,-2,-4} at 16 B/iter.
# local
def xa_r4a_macc_u8_ir(lbl):
    a0 = xa_be_a64_emit_imm64_onto(
        6,
        1012760212052510728,
        xa_be_a64_emit_imm64_onto(
            5,
            434038829347897344,
            cons([sym("sub-i"), 31, 31, 48], [[sym("lbl"), lbl]])
        )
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
                                                                                                                                                                                                                                                    cons([sym("ldr-x"), 10, 15, 48], __th_30)
                                                                                                                                                                                                                                            )(cons([sym("add-r"), 15, 2, 13], __th_29))
                                                                                                                                                                                                                                    )(cons([sym("ldr-x"), 9, 14, 0], __th_28))
                                                                                                                                                                                                                            )(cons([sym("add-r"), 14, 17, 13], __th_27))
                                                                                                                                                                                                                    )(cons([sym("ubfm"), 13, 8, 61, 60], __th_26))
                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr4m_in"], __th_25))
                                                                                                                                                                                                    )(cons([sym("movz"), 8, 0, 0], __th_24))
                                                                                                                                                                                            )(cons([sym("v-mov"), 3, 5], __th_23))
                                                                                                                                                                                    )(cons([sym("v-mov"), 2, 5], __th_22))
                                                                                                                                                                            )(cons([sym("v-mov"), 1, 5], __th_21))
                                                                                                                                                                    )(cons([sym("v-mov"), 0, 5], __th_20))
                                                                                                                                                            )(cons([sym("lbl"), ".Lr4m_out"], __th_19))
                                                                                                                                                    )(cons([sym("ldr-x"), 12, 2, 0], __th_18))
                                                                                                                                            )(cons(xa_r4a_r2(1308888064, 6, 6), __th_17))
                                                                                                                                    )(cons([sym("sub-r"), 6, 31, 6], __th_16))
                                                                                                                            )(cons([sym("ldr-x"), 6, 2, 88], __th_15))
                                                                                                                    )(cons(xa_r4a_r2(1308888064, 5, 5), __th_14))
                                                                                                            )(cons([sym("ldr-x"), 5, 2, 80], __th_13))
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
    )(a0)
    a2 = xa_r4a_macc_load(a1)
    return reverse(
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
                                                                                                                                                                                                                                                                        (lambda __th_33: cons([sym("ret")], __th_33))(cons([sym("str-x"), 31, 28, 224], __th_32))
                                                                                                                                                                                                                                                                )(cons([sym("movz"), 0, 0, 0], __th_31))
                                                                                                                                                                                                                                                        )(cons([sym("add-i"), 31, 31, 48], __th_30))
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
        )(a2)
    )

# Emit `rt_r4_resample_h_hw(x0=dst16, x1=src, x2=tidx, x3=tw, x4=toff, x5=params) -> x0=0`.
# NEON ch==4 horizontal resampler with exact 64-bit `smlal`/`smlal2` accumulators + deterministic clamp_i32.
# local
def xa_r4a_resample_h_ir(lbl):
    return reverse(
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
        )([[sym("lbl"), lbl]])
    )

# Emit `rt_r4_resample_v16_hw(x0=dst, x1=hbuf, x2=hstr, x3=tidx, x4=tw, x5=desc) -> x0=0`.
# NEON vertical resampler with exact 64-bit `smlal`/`smlal2` accumulators for all i32 hbuf values.
# local
def xa_r4a_resample_v16_ir(lbl):
    return reverse(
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
        )([[sym("lbl"), lbl]])
    )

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
                al_truthy(xa_be_a64_ab_trap_p(head(tail(al_vec_ref(v, al_wrap((j + 1))))))) and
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
                                                                                xa_be_a64_lh_vec_tail(v, p2, e2, None),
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

# Last element of a non-empty list `xs`.
# local
def xa_be_a64_sb_last(xs):
    if (tail(xs) is None):
        return head(xs)
    else:
        return xa_be_a64_sb_last(tail(xs))

# Mark all subsequent run indices `ps` into `drop-m` pointing to hoisted reg `xt`.
# local
def xa_be_a64_sb_mark_drops(ps, xt, drop_m):
    if (ps is None):
        return drop_m
    else:
        return xa_be_a64_sb_mark_drops(tail(ps), xt, map_put(drop_m, head(ps), xt))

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
        pl = xa_be_a64_sb_last(ps)
        if (not al_truthy(xa_be_a64_sb_base_inv_p(v, p0, pl, n, p0, jcnt, jsrc, lbl_m, lin_m, base))):
            return xa_be_a64_sb_assign(tail(runs), v, n, seg_s, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, seg_used, first_m, drop_m)
        else:
            busy = (seg_used | xa_be_a64_sb_busy(v, p0, al_wrap((pl + 1)), n, p0, jcnt, jsrc, lbl_m, lin_m, 0))
            p2 = al_wrap((pl + 2))
            e2 = (al_wrap((p2 + 36)) if (al_wrap((p2 + 36)) < n) else n)
            tail_2 = (xa_be_a64_lh_vec_tail(v, p2, e2, None) if (p2 < n) else None)
            xt = xa_be_a64_sb_find_free(0, busy, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)
            if (xt < 0):
                return xa_be_a64_sb_assign(tail(runs), v, n, seg_s, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, seg_used, first_m, drop_m)
            else:
                return xa_be_a64_sb_assign(tail(runs), v, n, seg_s, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, (seg_used | al_wrap((1 << (xt & 63)))), map_put(first_m, p0, xt), xa_be_a64_sb_mark_drops(tail(ps), xt, drop_m))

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

# Selftest helper: run full `xa-be-a64-post-peep-ex` on synthetic IR with `safe-min = -128` and `fp-only = nil`.
# local
def xa_be_a64_w2_pp(ir):
    return xa_be_a64_post_peep_ex(ir, None, True, None, -128, None)

# Wave-2 Track B unit selftest part 1: left-shift cmp, gap-1 mul/mov/cset-add, tbz, zero-store, gap-1 ldp, rev-mov, prologue fold.
# local
def xa_be_a64_wave2_selftest_a():
    sc_ok = xa_be_a64_w2_pp([
        [sym("ubfm"), 3, 1, 60, 59],
        [sym("cmp-r"), 3, 2],
        [sym("bcond"), "lt", 10],
        [sym("movz"), 0, 1, 0],
        [sym("ret")],
        [sym("lbl"), 10],
        [sym("movz"), 0, 2, 0],
        [sym("ret")]
    ])
    sc_mi = xa_be_a64_w2_pp([
        [sym("ubfm"), 3, 1, 60, 59],
        [sym("cmp-r"), 3, 2],
        [sym("bcond"), "mi", 10],
        [sym("movz"), 0, 1, 0],
        [sym("ret")],
        [sym("lbl"), 10],
        [sym("movz"), 0, 2, 0],
        [sym("ret")]
    ])
    sc_lv = xa_be_a64_w2_pp([
        [sym("ubfm"), 3, 1, 60, 59],
        [sym("cmp-r"), 3, 2],
        [sym("bcond"), "lt", 10],
        [sym("movz"), 0, 1, 0],
        [sym("ret")],
        [sym("lbl"), 10],
        [sym("mov-rr"), 0, 3],
        [sym("ret")]
    ])
    sc_cs = xa_be_a64_w2_pp([[sym("ubfm"), 3, 1, 60, 59], [sym("cmp-r"), 3, 2], [sym("csel"), 0, 3, 2, "lt"], [sym("ret")]])
    mg_ok = xa_be_a64_w2_pp([[sym("mul"), 3, 1, 2], [sym("ldr-x"), 6, 7, 8], [sym("sub-r"), 0, 6, 3], [sym("ret")]])
    mg_hz = xa_be_a64_w2_pp([[sym("mul"), 3, 1, 2], [sym("ldr-x"), 1, 7, 8], [sym("sub-r"), 0, 6, 3], [sym("ret")]])
    mv_ok = xa_be_a64_w2_pp([
        [sym("mov-rr"), 3, 4],
        [sym("movz"), 9, 5, 0],
        [sym("str-rx"), 9, 3, 5, 0],
        [sym("movz"), 0, 0, 0],
        [sym("ret")]
    ])
    ca_ok = xa_be_a64_w2_pp([
        [sym("adds-r"), 0, 0, 9],
        [sym("cset"), 9, "cs"],
        [sym("add-r"), 8, 8, 10],
        [sym("add-r"), 8, 8, 9],
        [sym("add-r"), 0, 0, 8],
        [sym("ret")]
    ])
    tb_ok = xa_be_a64_w2_pp([
        [sym("and-bm"), 3, 1, 63, 0],
        [sym("cbz"), 3, 10],
        [sym("movz"), 0, 1, 0],
        [sym("ret")],
        [sym("lbl"), 10],
        [sym("movz"), 0, 2, 0],
        [sym("ret")]
    ])
    tb_lv = xa_be_a64_w2_pp([
        [sym("and-bm"), 3, 1, 63, 0],
        [sym("cbz"), 3, 10],
        [sym("movz"), 0, 1, 0],
        [sym("ret")],
        [sym("lbl"), 10],
        [sym("mov-rr"), 0, 3],
        [sym("ret")]
    ])
    zs_ok = xa_be_a64_w2_pp([[sym("movz"), 3, 0, 0], [sym("str-w"), 3, 1, 4], [sym("movz"), 0, 0, 0], [sym("ret")]])
    zs_hz = xa_be_a64_w2_pp([[sym("movz"), 3, 0, 0], [sym("str-x"), 3, 3, 8], [sym("movz"), 0, 0, 0], [sym("ret")]])
    gl_ok = xa_be_a64_pp_re_pair(
        [[sym("ldr-x"), 1, 3, 0], [sym("movz"), 5, 7, 0], [sym("ldr-x"), 2, 3, 8], [sym("ret")]],
        None,
        -128
    )
    gl_mk = xa_be_a64_pp_re_pair(
        [[sym("ldr-x"), 1, 3, 0], [sym("movk"), 3, 1, 16], [sym("ldr-x"), 2, 3, 8], [sym("ret")]],
        None,
        -128
    )
    gl_eq = xa_be_a64_pp_re_pair(
        [[sym("ldr-x"), 1, 3, 0], [sym("movz"), 5, 7, 0], [sym("ldr-x"), 1, 3, 8], [sym("ret")]],
        None,
        -128
    )
    gl_lr = xa_be_a64_pp_re_pair(
        [[sym("ldr-x"), 1, 30, 0], [sym("add-i"), 30, 30, 8], [sym("ldr-x"), 2, 30, 8], [sym("ret")]],
        None,
        -128
    )
    gs_sp = xa_be_a64_pp_re_pair(
        [[sym("str-x"), 1, 31, 0], [sym("ldur-x"), 2, 29, -32], [sym("str-x"), 2, 31, 8], [sym("ret")]],
        None,
        -128
    )
    rm_ok = xa_be_a64_pp_clean_rev_mov([[sym("mov-rr"), 1, 2], [sym("mov-rr"), 2, 1], [sym("mov-rr"), 3, 3], [sym("ret")]])
    df_ok = xa_be_a64_pp_fold_dead_fp_st([
        [sym("stp-pre"), 29, 30, 31, -2],
        [sym("mov-rr"), 29, 31],
        [sym("stp-off"), 16, 19, 29, -6],
        [sym("stur-x"), 0, 29, -48],
        [sym("ret")]
    ], -128)
    df_ac = xa_be_a64_pp_fold_dead_fp_st([
        [sym("stp-pre"), 29, 30, 31, -2],
        [sym("mov-rr"), 29, 31],
        [sym("bl"), "rt_b_vec_ref"],
        [sym("stp-off"), 16, 2, 29, -4],
        [sym("stur-x"), 3, 29, -32],
        [sym("ret")]
    ], -128)
    df_ua = xa_be_a64_pp_fold_dead_fp_st([
        [sym("stp-pre"), 29, 30, 31, -2],
        [sym("mov-rr"), 29, 31],
        [sym("stp-off"), 16, 19, 29, -6],
        [sym("stur-x"), 5, 29, -44],
        [sym("stur-x"), 0, 29, -48],
        [sym("ret")]
    ], -128)
    fp_sp = xa_be_a64_pp_fwd_fp_reloads(
        [
            [sym("lbl"), "f"],
            [sym("stur-x"), 1, 29, -32],
            [sym("str-x"), 2, 31, 0],
            [sym("ldur-x"), 3, 29, -32],
            [sym("ret")]
        ],
        -128
    )
    fp_sp2 = xa_be_a64_pp_fwd_fp_reloads(
        [
            [sym("lbl"), "f"],
            [sym("stur-x"), 1, 29, -32],
            [sym("stp-off"), 2, 4, 31, 0],
            [sym("ldur-x"), 3, 29, -32],
            [sym("ret")]
        ],
        -128
    )
    fp_ua = xa_be_a64_pp_fwd_fp_reloads(
        [
            [sym("lbl"), "f"],
            [sym("stur-x"), 1, 29, -32],
            [sym("stur-x"), 2, 29, -28],
            [sym("ldur-x"), 3, 29, -32],
            [sym("ret")]
        ],
        -128
    )
    return (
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
                                                                                                xa_be_a64_ir_has_exact_op_p(fp_ua, [sym("ldur-x"), 3, 29, -32])
                                                                                                if al_truthy(xa_be_a64_ir_has_exact_op_p(fp_sp2, [sym("ldur-x"), 3, 29, -32]))
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(fp_sp, [sym("ldur-x"), 3, 29, -32]))
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(df_ua, [sym("stp-off"), 16, 19, 29, -6]))
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(df_ac, [sym("stp-off"), 16, 2, 29, -4]))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xa_be_a64_ir_has_exact_op_p(df_ok, [sym("stp-off"), 0, 19, 29, -6]))
                                                                                else None
                                                                            )
                                                                            if al_equal(rm_ok, [[sym("mov-rr"), 1, 2], [sym("ret")]])
                                                                            else None
                                                                        )
                                                                        if (not al_truthy(xa_be_a64_ir_has_op_p(gs_sp, sym("stp-off"))))
                                                                        else None
                                                                    )
                                                                    if (not al_truthy(xa_be_a64_ir_has_op_p(gl_lr, sym("ldp-off"))))
                                                                    else None
                                                                )
                                                                if (not al_truthy(xa_be_a64_ir_has_op_p(gl_eq, sym("ldp-off"))))
                                                                else None
                                                            )
                                                            if (not al_truthy(xa_be_a64_ir_has_op_p(gl_mk, sym("ldp-off"))))
                                                            else None
                                                        )
                                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(gl_ok, [sym("ldp-off"), 1, 2, 3, 0]))
                                                        else None
                                                    )
                                                    if (not al_truthy(xa_be_a64_ir_has_exact_op_p(zs_hz, [sym("str-x"), 31, 3, 8])))
                                                    else None
                                                )
                                                if al_truthy(xa_be_a64_ir_has_exact_op_p(zs_ok, [sym("str-w"), 31, 1, 4]))
                                                else None
                                            )
                                            if (not al_truthy(xa_be_a64_ir_has_op_p(tb_lv, sym("tbz"))))
                                            else None
                                        )
                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(tb_ok, [sym("tbz"), 1, 1, 10]))
                                        else None
                                    )
                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(ca_ok, [sym("csinc"), 8, 8, 8, "cc"]))
                                    else None
                                )
                                if al_truthy(xa_be_a64_ir_has_exact_op_p(mv_ok, [sym("str-rx"), 9, 4, 5, 0]))
                                else None
                            )
                            if (not al_truthy(xa_be_a64_ir_has_op_p(mg_hz, sym("msub"))))
                            else None
                        )
                        if al_truthy(xa_be_a64_ir_has_op_p(mg_ok, sym("msub")))
                        else None
                    )
                    if (not al_truthy(xa_be_a64_ir_has_op_p(sc_cs, sym("cmp-r-lsl"))))
                    else None
                )
                if (not al_truthy(xa_be_a64_ir_has_op_p(sc_lv, sym("cmp-r-lsl"))))
                else None
            )
            if (not al_truthy(xa_be_a64_ir_has_op_p(sc_mi, sym("cmp-r-lsl"))))
            else None
        )
        if al_truthy(xa_be_a64_ir_has_op_p(sc_ok, sym("cmp-r-lsl")))
        else None
    )

# Wave-2 Track B unit selftest part 2: cold-diamond segment and loop base hoisting (positive + hostile-negative).
# local
def xa_be_a64_wave2_selftest_b():
    sb_ok = xa_be_a64_w2_pp([
        [sym("add-i"), 16, 0, 11],
        [sym("ldr-rx"), 2, 16, 3, 0],
        [sym("cbz"), 2, 20],
        [sym("lbl"), 10],
        [sym("add-i"), 16, 0, 11],
        [sym("ldr-rx"), 4, 16, 5, 0],
        [sym("add-r"), 0, 2, 4],
        [sym("ret")],
        [sym("lbl"), 20],
        [sym("add-r"), 2, 2, 6],
        [sym("cbnz"), 2, 10],
        [sym("b"), 30],
        [sym("lbl"), 30],
        [sym("movz"), 0, 0, 0],
        [sym("ret")]
    ])
    sb_sk = xa_be_a64_w2_pp([
        [sym("cbz"), 1, 10],
        [sym("add-i"), 16, 0, 11],
        [sym("ldr-rx"), 2, 16, 3, 0],
        [sym("lbl"), 10],
        [sym("add-i"), 16, 0, 11],
        [sym("ldr-rx"), 4, 16, 5, 0],
        [sym("add-r"), 0, 2, 4],
        [sym("ret")]
    ])
    sb_wb = xa_be_a64_w2_pp([
        [sym("add-i"), 16, 0, 11],
        [sym("ldr-rx"), 2, 16, 3, 0],
        [sym("cbz"), 2, 20],
        [sym("lbl"), 10],
        [sym("add-i"), 16, 0, 11],
        [sym("ldr-rx"), 4, 16, 5, 0],
        [sym("add-r"), 0, 2, 4],
        [sym("ret")],
        [sym("lbl"), 20],
        [sym("add-i"), 0, 0, 8],
        [sym("b"), 10]
    ])
    sb_fp = xa_be_a64_w2_pp([
        [sym("add-i"), 16, 0, 11],
        [sym("ldr-rd"), 16, 16, 3, 0],
        [sym("add-i"), 16, 0, 11],
        [sym("ldr-rd"), 17, 16, 5, 0],
        [sym("mov-rr"), 0, 16],
        [sym("ret")]
    ])
    lh_cd = xa_be_a64_w2_pp([
        [sym("movz"), 9, 0, 0],
        [sym("lbl"), 1],
        [sym("cmp-r"), 9, 3],
        [sym("bcond"), "cs", 20],
        [sym("lbl"), 11],
        [sym("add-i"), 16, 0, 11],
        [sym("ldr-rx"), 2, 16, 9, 0],
        [sym("add-r"), 4, 4, 2],
        [sym("add-i"), 9, 9, 1],
        [sym("cmp-i"), 9, 100],
        [sym("bcond"), "lt", 1],
        [sym("mov-rr"), 0, 4],
        [sym("ret")],
        [sym("lbl"), 20],
        [sym("add-r"), 9, 9, 3],
        [sym("cmp-r"), 9, 3],
        [sym("bcond"), "lo", 11],
        [sym("bl"), "rt_prim_oob"],
        [sym("brk"), 0]
    ])
    return (
        (
            (
                (
                    al_bool((not al_truthy(xa_be_a64_ir_has_exact_op_p(lh_cd, [sym("add-i"), 16, 0, 11]))))
                    if al_truthy(xa_be_a64_ir_has_exact_op_p(sb_fp, [sym("add-i"), 16, 0, 11]))
                    else None
                )
                if al_truthy(xa_be_a64_ir_has_exact_op_p(sb_wb, [sym("add-i"), 16, 0, 11]))
                else None
            )
            if al_truthy(xa_be_a64_ir_has_exact_op_p(sb_sk, [sym("add-i"), 16, 0, 11]))
            else None
        )
        if (not al_truthy(xa_be_a64_ir_has_exact_op_p(sb_ok, [sym("add-i"), 16, 0, 11])))
        else None
    )

# Run both parts of the Wave-2 Track B AArch64 unit selftest.
def xa_be_a64_wave2_selftest():
    return (xa_be_a64_wave2_selftest_b() if al_truthy(xa_be_a64_wave2_selftest_a()) else None)

