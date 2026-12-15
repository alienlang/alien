# [Alien pure view (python) | 37 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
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

# Shared NEON BT.601 RGB->YCbCr 4-pixel helper (R=v3, G=v4, B=v5 8h -> Y=v28, Cb=v29, Cr=v30 8h).
# Hoisted constants: v20=19595, v21=38470, v22=7471, v23=-27439, v24=32768, v25=8421375, v26=-11059, v27=-21709, v31=-5329.
# local
def xa_r5a_ycc4_half(is_hi, a):
    uop = (1863361536 if al_truthy(is_hi) else 789619712)
    nop = (1314998272 if al_truthy(is_hi) else 241256448)
    __th_1 = a
    __th_2 = cons(xa_r4a_r2(uop, 16, 3), __th_1)
    __th_3 = cons(xa_r4a_r2(uop, 17, 4), __th_2)
    __th_4 = cons(xa_r4a_r2(uop, 18, 5), __th_3)
    __th_5 = cons([sym("v-mov"), 19, 24], __th_4)
    __th_6 = cons(xa_r4a_r3(1319146496, 19, 16, 20), __th_5)
    __th_7 = cons(xa_r4a_r3(1319146496, 19, 17, 21), __th_6)
    __th_8 = cons(xa_r4a_r3(1319146496, 19, 18, 22), __th_7)
    __th_9 = cons(xa_r4a_r2(1328546816, 19, 19), __th_8)
    __th_10 = cons(xa_r4a_r2(nop, 28, 19), __th_9)
    __th_11 = cons([sym("v-mov"), 19, 25], __th_10)
    __th_12 = cons(xa_r4a_r3(1319146496, 19, 16, 26), __th_11)
    __th_13 = cons(xa_r4a_r3(1319146496, 19, 17, 27), __th_12)
    __th_14 = cons(xa_r4a_r3(1319146496, 19, 18, 24), __th_13)
    __th_15 = cons(xa_r4a_r2(1328546816, 19, 19), __th_14)
    __th_16 = cons(xa_r4a_r2(nop, 29, 19), __th_15)
    __th_17 = cons([sym("v-mov"), 19, 25], __th_16)
    __th_18 = cons(xa_r4a_r3(1319146496, 19, 16, 24), __th_17)
    __th_19 = cons(xa_r4a_r3(1319146496, 19, 17, 23), __th_18)
    __th_20 = cons(xa_r4a_r3(1319146496, 19, 18, 31), __th_19)
    __th_21 = cons(xa_r4a_r2(1328546816, 19, 19), __th_20)
    return cons(xa_r4a_r2(nop, 30, 19), __th_21)

# Shared NEON RGB->YCbCr 8-pixel half-step from (v0=R, v1=G, v2=B 16b) -> v6=Y(16b), v7=Cb(16b), [sp+cr-off]=Cr(8b).
# local
def xa_r5a_ycc_row8(is_hi, cr_off, a):
    uop = (1862837248 if al_truthy(is_hi) else 789095424)
    qop = (1847666688 if al_truthy(is_hi) else 773924864)
    __th_1 = xa_r5a_ycc4_half(True, xa_r5a_ycc4_half(None, (
        lambda __th_1:
            (
                lambda __th_2:
                    (lambda __th_3: cons(xa_r4a_r2(uop, 5, 2), __th_3))(cons(xa_r4a_r2(uop, 4, 1), __th_2))
            )(cons(xa_r4a_r2(uop, 3, 0), __th_1))
    )(a)))
    __th_2 = cons(xa_r4a_r2(qop, 6, 28), __th_1)
    __th_3 = cons(xa_r4a_r2(qop, 7, 29), __th_2)
    __th_4 = cons(xa_r4a_r2(773924864, 3, 30), __th_3)
    return cons([sym("str-d"), 3, 31, ((cr_off + 8) if al_truthy(is_hi) else cr_off)], __th_4)

# Hoist BT.601 RGB->YCbCr constants into v20..v27, v31.
# local
def xa_r5a_hoist_rgb_ycc(acc):
    __th_1 = acc
    __th_2 = xa_r5a_dup_s4_full(20, 19595, __th_1)
    __th_3 = xa_r5a_dup_s4_full(21, 38470, __th_2)
    __th_4 = xa_r5a_dup_s4_full(22, 7471, __th_3)
    __th_5 = xa_r5a_dup_s4_full(23, -27439, __th_4)
    __th_6 = xa_r5a_dup_s4_full(24, 32768, __th_5)
    __th_7 = xa_r5a_dup_s4_full(25, 8421375, __th_6)
    __th_8 = xa_r5a_dup_s4_full(26, -11059, __th_7)
    __th_9 = xa_r5a_dup_s4_full(27, -21709, __th_8)
    return xa_r5a_dup_s4_full(31, -5329, __th_9)

# Emit AArch64 NEON single-row color kernels: flt 9 bpp=3/4 (1:1 YCbCr->RGB24/RGBA32),
# flt 10 bpp=3/4 (4:2:0 fancy row YCbCr->RGB24/RGBA32), and flt 11 bpp=11 (RGB24->4:2:0 strip pair).
# Entry: x0=flt, x1=dp, x2=rp, x3=pp, x4=rb, x5=bpp, x15=fbm>>12. Uses only x0..x17, v0..v7, v16..v31!
# local
def xa_r5a_color_row_onto(acc):
    __th_1 = acc
    __th_2 = cons([sym("cmp-i"), 0, 9], __th_1)
    __th_3 = cons([sym("bcond"), "eq", ".Lr5a_c9"], __th_2)
    __th_4 = cons([sym("cmp-i"), 0, 11], __th_3)
    __th_5 = cons([sym("bcond"), "eq", ".Lr5a_c11"], __th_4)
    __th_6 = cons([sym("cmp-i"), 0, 10], __th_5)
    __th_7 = cons([sym("bcond"), "ne", ".Lr5a_col_z"], __th_6)
    __th_8 = cons([sym("cmp-i"), 5, 13], __th_7)
    __th_9 = cons([sym("bcond"), "eq", ".Lr5a_nv12"], __th_8)
    __th_10 = cons([sym("cmp-i"), 5, 3], __th_9)
    __th_11 = cons([sym("bcond"), "eq", ".Lr5a_c10r"], __th_10)
    __th_12 = cons([sym("cmp-i"), 5, 4], __th_11)
    __th_13 = cons([sym("bcond"), "ne", ".Lr5a_color"], __th_12)
    __th_14 = cons([sym("lbl"), ".Lr5a_c10r"], __th_13)
    __th_15 = cons([sym("add-i"), 8, 4, 1], __th_14)
    __th_16 = cons([sym("ubfm"), 8, 8, 1, 63], __th_15)
    __th_17 = cons([sym("cmp-i"), 8, 10], __th_16)
    __th_18 = cons([sym("bcond"), "lo", ".Lr5a_col_z"], __th_17)
    __th_19 = cons([sym("cmp-i"), 4, 20], __th_18)
    __th_20 = cons([sym("bcond"), "lo", ".Lr5a_col_z"], __th_19)
    __th_21 = cons([sym("sub-i"), 6, 8, 2], __th_20)
    __th_22 = cons([sym("ubfm"), 6, 6, 3, 63], __th_21)
    __th_23 = cons([sym("ubfm"), 6, 6, 60, 59], __th_22)
    __th_24 = cons([sym("sub-i"), 7, 4, 4], __th_23)
    __th_25 = cons([sym("ubfm"), 7, 7, 4, 63], __th_24)
    __th_26 = cons([sym("ubfm"), 7, 7, 60, 59], __th_25)
    __th_27 = cons([sym("cmp-r"), 7, 6], __th_26)
    __th_28 = cons([sym("bcond"), "hs", ".Lr5a_c10m"], __th_27)
    __th_29 = cons([sym("mov-rr"), 6, 7], __th_28)
    __th_30 = cons([sym("lbl"), ".Lr5a_c10m"], __th_29)
    __th_31 = cons([sym("cbz"), 6, ".Lr5a_col_z"], __th_30)
    __th_32 = cons([sym("add-r"), 9, 3, 8], __th_31)
    __th_33 = cons([sym("add-r"), 10, 9, 8], __th_32)
    __th_34 = cons([sym("add-r"), 11, 10, 8], __th_33)
    __th_35 = cons([sym("add-i"), 2, 2, 2], __th_34)
    __th_36 = cons([sym("mov-rr"), 12, 6], __th_35)
    __th_37 = cons([sym("cmp-i"), 5, 3], __th_36)
    __th_38 = cons([sym("bcond"), "eq", ".Lr5a_c10a3"], __th_37)
    __th_39 = cons([sym("add-i"), 1, 1, 8], __th_38)
    __th_40 = cons([sym("b"), ".Lr5a_c10h"], __th_39)
    __th_41 = cons([sym("lbl"), ".Lr5a_c10a3"], __th_40)
    __th_42 = cons([sym("add-i"), 1, 1, 6], __th_41)
    __th_43 = cons([sym("lbl"), ".Lr5a_c10h"], __th_42)
    __th_44 = xa_r5a_dup_s4_full(20, 91881, __th_43)
    __th_45 = xa_r5a_dup_s4_full(21, -22554, __th_44)
    __th_46 = xa_r5a_dup_s4_full(22, -46802, __th_45)
    __th_47 = xa_r5a_dup_s4_full(23, 116130, __th_46)
    __th_48 = xa_r5a_dup_s4_full(24, 32768, __th_47)
    __th_49 = cons([sym("movz"), 14, 128, 0], __th_48)
    __th_50 = cons(xa_r4a_r2(1308756992, 26, 14), __th_49)
    __th_51 = cons([sym("movz"), 14, 8, 0], __th_50)
    __th_52 = cons(xa_r4a_r2(1308756992, 27, 14), __th_51)
    __th_53 = cons([sym("movn"), 13, 0, 0], __th_52)
    __th_54 = cons([sym("movz"), 14, 255, 0], __th_53)
    __th_55 = cons(xa_r4a_r2(1308691456, 19, 14), __th_54)
    __th_56 = cons([sym("lbl"), ".Lr5a_c10lp"], __th_55)
    __th_57 = xa_r5a_fancy_ch(3, 9, 4, 5, True, __th_56)
    __th_58 = xa_r5a_fancy_ch(10, 11, 6, 7, True, __th_57)
    __th_59 = cons(xa_r4a_r2(1019282432, 0, 2), __th_58)
    __th_60 = cons(xa_r4a_r2(1862837248, 1, 0), __th_59)
    __th_61 = cons(xa_r4a_r2(789095424, 0, 0), __th_60)
    __th_62 = xa_r5a_jpeg_ycc8(0, 4, 6, __th_61)
    __th_63 = cons(xa_r4a_r2(773924864, 16, 28), __th_62)
    __th_64 = cons(xa_r4a_r2(773924864, 17, 29), __th_63)
    __th_65 = cons(xa_r4a_r2(773924864, 18, 30), __th_64)
    __th_66 = xa_r5a_jpeg_ycc8(1, 5, 7, __th_65)
    __th_67 = cons(xa_r4a_r2(1847666688, 16, 28), __th_66)
    __th_68 = cons(xa_r4a_r2(1847666688, 17, 29), __th_67)
    __th_69 = cons(xa_r4a_r2(1847666688, 18, 30), __th_68)
    __th_70 = cons([sym("cmp-i"), 5, 4], __th_69)
    __th_71 = cons([sym("bcond"), "eq", ".Lr5a_c10s4"], __th_70)
    __th_72 = cons([sym("raw-u32"), 1285505072], __th_71)
    __th_73 = cons([sym("b"), ".Lr5a_c10nx"], __th_72)
    __th_74 = cons([sym("lbl"), ".Lr5a_c10s4"], __th_73)
    __th_75 = cons([sym("raw-u32"), 1285488688], __th_74)
    __th_76 = cons([sym("lbl"), ".Lr5a_c10nx"], __th_75)
    __th_77 = cons([sym("add-i"), 3, 3, 8], __th_76)
    __th_78 = cons([sym("add-i"), 9, 9, 8], __th_77)
    __th_79 = cons([sym("add-i"), 10, 10, 8], __th_78)
    __th_80 = cons([sym("add-i"), 11, 11, 8], __th_79)
    __th_81 = cons([sym("sub-i"), 12, 12, 16], __th_80)
    __th_82 = cons([sym("cbnz"), 12, ".Lr5a_c10lp"], __th_81)
    __th_83 = cons([sym("mov-rr"), 0, 6], __th_82)
    __th_84 = cons([sym("b"), ".Lr5a_col_r"], __th_83)
    __th_85 = cons([sym("lbl"), ".Lr5a_c9"], __th_84)
    __th_86 = cons([sym("cmp-i"), 5, 3], __th_85)
    __th_87 = cons([sym("bcond"), "eq", ".Lr5a_c9ok"], __th_86)
    __th_88 = cons([sym("cmp-i"), 5, 4], __th_87)
    __th_89 = cons([sym("bcond"), "ne", ".Lr5a_col_z"], __th_88)
    __th_90 = cons([sym("lbl"), ".Lr5a_c9ok"], __th_89)
    __th_91 = cons([sym("ubfm"), 6, 4, 4, 63], __th_90)
    __th_92 = cons([sym("ubfm"), 6, 6, 60, 59], __th_91)
    __th_93 = cons([sym("cbz"), 6, ".Lr5a_col_z"], __th_92)
    __th_94 = cons([sym("add-r"), 9, 3, 4], __th_93)
    __th_95 = cons([sym("mov-rr"), 12, 6], __th_94)
    __th_96 = xa_r5a_dup_s4_full(20, 91881, __th_95)
    __th_97 = xa_r5a_dup_s4_full(21, -22554, __th_96)
    __th_98 = xa_r5a_dup_s4_full(22, -46802, __th_97)
    __th_99 = xa_r5a_dup_s4_full(23, 116130, __th_98)
    __th_100 = xa_r5a_dup_s4_full(24, 32768, __th_99)
    __th_101 = cons([sym("movz"), 14, 128, 0], __th_100)
    __th_102 = cons(xa_r4a_r2(1308756992, 26, 14), __th_101)
    __th_103 = cons([sym("movz"), 14, 255, 0], __th_102)
    __th_104 = cons(xa_r4a_r2(1308691456, 19, 14), __th_103)
    __th_105 = cons([sym("lbl"), ".Lr5a_c9lp"], __th_104)
    __th_106 = cons(xa_r4a_r2(1019282432, 0, 2), __th_105)
    __th_107 = cons(xa_r4a_r2(1862837248, 1, 0), __th_106)
    __th_108 = cons(xa_r4a_r2(789095424, 0, 0), __th_107)
    __th_109 = cons(xa_r4a_r2(1019282432, 4, 3), __th_108)
    __th_110 = cons(xa_r4a_r2(1862837248, 5, 4), __th_109)
    __th_111 = cons(xa_r4a_r2(789095424, 4, 4), __th_110)
    __th_112 = cons([sym("v-sub"), sym("h8"), 4, 4, 26], __th_111)
    __th_113 = cons([sym("v-sub"), sym("h8"), 5, 5, 26], __th_112)
    __th_114 = cons(xa_r4a_r2(1019282432, 6, 9), __th_113)
    __th_115 = cons(xa_r4a_r2(1862837248, 7, 6), __th_114)
    __th_116 = cons(xa_r4a_r2(789095424, 6, 6), __th_115)
    __th_117 = cons([sym("v-sub"), sym("h8"), 6, 6, 26], __th_116)
    __th_118 = cons([sym("v-sub"), sym("h8"), 7, 7, 26], __th_117)
    __th_119 = xa_r5a_jpeg_ycc8(0, 4, 6, __th_118)
    __th_120 = cons(xa_r4a_r2(773924864, 16, 28), __th_119)
    __th_121 = cons(xa_r4a_r2(773924864, 17, 29), __th_120)
    __th_122 = cons(xa_r4a_r2(773924864, 18, 30), __th_121)
    __th_123 = xa_r5a_jpeg_ycc8(1, 5, 7, __th_122)
    __th_124 = cons(xa_r4a_r2(1847666688, 16, 28), __th_123)
    __th_125 = cons(xa_r4a_r2(1847666688, 17, 29), __th_124)
    __th_126 = cons(xa_r4a_r2(1847666688, 18, 30), __th_125)
    __th_127 = cons([sym("cmp-i"), 5, 4], __th_126)
    __th_128 = cons([sym("bcond"), "eq", ".Lr5a_c9s4"], __th_127)
    __th_129 = cons([sym("raw-u32"), 1285505072], __th_128)
    __th_130 = cons([sym("b"), ".Lr5a_c9nx"], __th_129)
    __th_131 = cons([sym("lbl"), ".Lr5a_c9s4"], __th_130)
    __th_132 = cons([sym("raw-u32"), 1285488688], __th_131)
    __th_133 = cons([sym("lbl"), ".Lr5a_c9nx"], __th_132)
    __th_134 = cons([sym("sub-i"), 12, 12, 16], __th_133)
    __th_135 = cons([sym("cbnz"), 12, ".Lr5a_c9lp"], __th_134)
    __th_136 = cons([sym("mov-rr"), 0, 6], __th_135)
    return cons([sym("b"), ".Lr5a_col_r"], __th_136)

# Emit AArch64 NEON `flt 11 bpp=11` RGB24 -> 4:2:0 YCbCr strip pair (16px/iter, exact +1/+2 chroma bias).
# Entry: x1=y0p, x2=s0p, x3=s1p, x4=rb, x5=bpp, x15=fbm>>12 (bits 0..3=cr, bits 4..27=pw_s).
# local
def xa_r5a_color_rgb420_onto(acc):
    __th_1 = acc
    __th_2 = cons([sym("lbl"), ".Lr5a_c11"], __th_1)
    __th_3 = cons([sym("cmp-i"), 5, 11], __th_2)
    __th_4 = cons([sym("bcond"), "ne", ".Lr5a_col_z"], __th_3)
    __th_5 = cons([sym("ubfm"), 17, 4, 4, 63], __th_4)
    __th_6 = cons([sym("ubfm"), 17, 17, 60, 59], __th_5)
    __th_7 = cons([sym("cbz"), 17, ".Lr5a_col_z"], __th_6)
    __th_8 = cons([sym("sub-i"), 31, 31, 64], __th_7)
    __th_9 = cons([sym("ubfm"), 7, 15, 0, 3], __th_8)
    __th_10 = cons([sym("ubfm"), 8, 15, 4, 27], __th_9)
    __th_11 = cons([sym("add-r"), 9, 1, 8], __th_10)
    __th_12 = cons([sym("mul"), 10, 7, 8], __th_11)
    __th_13 = cons([sym("sub-r"), 10, 1, 10], __th_12)
    __th_14 = cons([sym("mul"), 11, 7, 8], __th_13)
    __th_15 = cons([sym("sub-r"), 10, 10, 11], __th_14)
    __th_16 = cons([sym("add-r-lsl"), 10, 10, 8, 4], __th_15)
    __th_17 = cons([sym("ubfm"), 11, 8, 1, 63], __th_16)
    __th_18 = cons([sym("mul"), 11, 7, 11], __th_17)
    __th_19 = cons([sym("add-r"), 10, 10, 11], __th_18)
    __th_20 = cons([sym("add-r-lsl"), 11, 10, 8, 2], __th_19)
    __th_21 = xa_r5a_hoist_rgb_ycc(__th_20)
    __th_22 = cons([sym("mov-rr"), 12, 17], __th_21)
    __th_23 = cons([sym("lbl"), ".Lr5a_c11lp"], __th_22)
    __th_24 = cons([sym("mov-rr"), 6, 2], __th_23)
    __th_25 = cons([sym("raw-u32"), 1279279296], __th_24)
    __th_26 = xa_r5a_ycc_row8(None, 16, __th_25)
    __th_27 = xa_r5a_ycc_row8(True, 16, __th_26)
    __th_28 = cons([sym("str-q"), 6, 1, 0], __th_27)
    __th_29 = cons([sym("str-q"), 7, 31, 0], __th_28)
    __th_30 = cons([sym("mov-rr"), 6, 3], __th_29)
    __th_31 = cons([sym("raw-u32"), 1279279296], __th_30)
    __th_32 = xa_r5a_ycc_row8(None, 48, __th_31)
    __th_33 = xa_r5a_ycc_row8(True, 48, __th_32)
    __th_34 = cons([sym("str-q"), 6, 9, 0], __th_33)
    __th_35 = cons([sym("str-q"), 7, 31, 32], __th_34)
    __th_36 = cons([sym("movz"), 13, 0, 0], __th_35)
    __th_37 = cons([sym("lbl"), ".Lr5a_c11c"], __th_36)
    __th_38 = cons([sym("add-i"), 14, 31, 0], __th_37)
    __th_39 = cons([sym("add-r-lsl"), 14, 14, 13, 1], __th_38)
    __th_40 = cons([sym("ldr-b"), 0, 14, 0], __th_39)
    __th_41 = cons([sym("ldr-b"), 15, 14, 1], __th_40)
    __th_42 = cons([sym("add-r"), 0, 0, 15], __th_41)
    __th_43 = cons([sym("ldr-b"), 15, 14, 32], __th_42)
    __th_44 = cons([sym("add-r"), 0, 0, 15], __th_43)
    __th_45 = cons([sym("ldr-b"), 15, 14, 33], __th_44)
    __th_46 = cons([sym("add-r"), 0, 0, 15], __th_45)
    __th_47 = cons([sym("ubfm"), 15, 13, 0, 0], __th_46)
    __th_48 = cons([sym("add-i"), 15, 15, 1], __th_47)
    __th_49 = cons([sym("add-r"), 0, 0, 15], __th_48)
    __th_50 = cons([sym("ubfm"), 0, 0, 2, 63], __th_49)
    __th_51 = cons([sym("str-rb"), 0, 10, 13, 0], __th_50)
    __th_52 = cons([sym("ldr-b"), 0, 14, 16], __th_51)
    __th_53 = cons([sym("ldr-b"), 15, 14, 17], __th_52)
    __th_54 = cons([sym("add-r"), 0, 0, 15], __th_53)
    __th_55 = cons([sym("ldr-b"), 15, 14, 48], __th_54)
    __th_56 = cons([sym("add-r"), 0, 0, 15], __th_55)
    __th_57 = cons([sym("ldr-b"), 15, 14, 49], __th_56)
    __th_58 = cons([sym("add-r"), 0, 0, 15], __th_57)
    __th_59 = cons([sym("ubfm"), 15, 13, 0, 0], __th_58)
    __th_60 = cons([sym("add-i"), 15, 15, 1], __th_59)
    __th_61 = cons([sym("add-r"), 0, 0, 15], __th_60)
    __th_62 = cons([sym("ubfm"), 0, 0, 2, 63], __th_61)
    __th_63 = cons([sym("str-rb"), 0, 11, 13, 0], __th_62)
    __th_64 = cons([sym("add-i"), 13, 13, 1], __th_63)
    __th_65 = cons([sym("cmp-i"), 13, 8], __th_64)
    __th_66 = cons([sym("bcond"), "lo", ".Lr5a_c11c"], __th_65)
    __th_67 = cons([sym("add-i"), 1, 1, 16], __th_66)
    __th_68 = cons([sym("add-i"), 9, 9, 16], __th_67)
    __th_69 = cons([sym("add-i"), 2, 2, 48], __th_68)
    __th_70 = cons([sym("add-i"), 3, 3, 48], __th_69)
    __th_71 = cons([sym("add-i"), 10, 10, 8], __th_70)
    __th_72 = cons([sym("add-i"), 11, 11, 8], __th_71)
    __th_73 = cons([sym("sub-i"), 12, 12, 16], __th_72)
    __th_74 = cons([sym("cbnz"), 12, ".Lr5a_c11lp"], __th_73)
    __th_75 = cons([sym("add-i"), 31, 31, 64], __th_74)
    __th_76 = cons([sym("mov-rr"), 0, 17], __th_75)
    return cons([sym("b"), ".Lr5a_col_r"], __th_76)

# Helper: emit AArch64 block address & table setup for flt=16 modes 0..3 (4:2:0), 4 (4:4:4), 5 (4:2:2), 6 (Gray), 7..9 (4:4:4 1/2..1/8).
# local
def xa_r5a_jdec_blk_addr(acc):
    __th_1 = acc
    __th_2 = cons([sym("lbl"), ".Lr5a_jdb_lp"], __th_1)
    __th_3 = cons([sym("ldr-x"), 1, 31, 512], __th_2)
    __th_4 = cons([sym("ldr-x"), 7, 31, 616], __th_3)
    __th_5 = cons([sym("ldr-x"), 9, 31, 744], __th_4)
    __th_6 = cons([sym("cmp-i"), 9, 4], __th_5)
    __th_7 = cons([sym("bcond"), "hs", ".Lr5a_jdb_ext"], __th_6)
    __th_8 = cons([sym("cmp-i"), 7, 4], __th_7)
    __th_9 = cons([sym("bcond"), "hs", ".Lr5a_jdb_c"], __th_8)
    __th_10 = cons([sym("movz"), 10, 4, 0], __th_9)
    __th_11 = cons([sym("sub-r"), 10, 10, 9], __th_10)
    __th_12 = cons([sym("lslv"), 0, 26, 10], __th_11)
    __th_13 = cons([sym("add-r"), 6, 19, 0], __th_12)
    __th_14 = cons([sym("sub-i"), 10, 10, 1], __th_13)
    __th_15 = cons([sym("movz"), 2, 1, 0], __th_14)
    __th_16 = cons([sym("lslv"), 2, 2, 10], __th_15)
    __th_17 = cons([sym("str-x"), 2, 31, 752], __th_16)
    __th_18 = cons([sym("ubfm"), 2, 7, 0, 0], __th_17)
    __th_19 = cons([sym("lslv"), 2, 2, 10], __th_18)
    __th_20 = cons([sym("add-r"), 6, 6, 2], __th_19)
    __th_21 = cons([sym("cmp-i"), 7, 2], __th_20)
    __th_22 = cons([sym("bcond"), "lo", ".Lr5a_jdb_y0"], __th_21)
    __th_23 = cons([sym("lslv"), 2, 1, 10], __th_22)
    __th_24 = cons([sym("add-r"), 6, 6, 2], __th_23)
    __th_25 = cons([sym("lbl"), ".Lr5a_jdb_y0"], __th_24)
    __th_26 = cons([sym("str-x"), 6, 31, 632], __th_25)
    __th_27 = cons([sym("str-x"), 1, 31, 640], __th_26)
    __th_28 = cons([sym("movz"), 2, 0, 0], __th_27)
    __th_29 = cons([sym("str-x"), 2, 31, 624], __th_28)
    __th_30 = cons([sym("add-i12"), 2, 21, 4], __th_29)
    __th_31 = cons([sym("str-x"), 2, 31, 648], __th_30)
    __th_32 = cons([sym("str-x"), 21, 31, 656], __th_31)
    __th_33 = cons([sym("add-i12"), 2, 21, 4], __th_32)
    __th_34 = cons([sym("add-i"), 2, 2, 512], __th_33)
    __th_35 = cons([sym("str-x"), 2, 31, 664], __th_34)
    __th_36 = cons([sym("b"), ".Lr5a_jdb_go"], __th_35)
    __th_37 = cons([sym("lbl"), ".Lr5a_jdb_ext"], __th_36)
    __th_38 = cons([sym("cmp-i"), 9, 5], __th_37)
    __th_39 = cons([sym("bcond"), "eq", ".Lr5a_jdb_m5"], __th_38)
    __th_40 = cons([sym("movz"), 10, 3, 0], __th_39)
    __th_41 = cons([sym("cmp-i"), 9, 7], __th_40)
    __th_42 = cons([sym("bcond"), "lo", ".Lr5a_jdb_m4"], __th_41)
    __th_43 = cons([sym("movz"), 10, 9, 0], __th_42)
    __th_44 = cons([sym("sub-r"), 10, 10, 9], __th_43)
    __th_45 = cons([sym("lbl"), ".Lr5a_jdb_m4"], __th_44)
    __th_46 = cons([sym("movz"), 2, 1, 0], __th_45)
    __th_47 = cons([sym("lslv"), 2, 2, 10], __th_46)
    __th_48 = cons([sym("str-x"), 2, 31, 752], __th_47)
    __th_49 = cons([sym("lslv"), 0, 26, 10], __th_48)
    __th_50 = cons([sym("add-r"), 6, 19, 0], __th_49)
    __th_51 = cons([sym("cbz"), 7, ".Lr5a_jdb_y0"], __th_50)
    __th_52 = cons([sym("lslv"), 2, 1, 10], __th_51)
    __th_53 = cons([sym("add-r"), 6, 6, 2], __th_52)
    __th_54 = cons([sym("cmp-i"), 7, 1], __th_53)
    __th_55 = cons([sym("bcond"), "eq", ".Lr5a_jdb_m41"], __th_54)
    __th_56 = cons([sym("add-r"), 6, 6, 1], __th_55)
    __th_57 = cons([sym("lbl"), ".Lr5a_jdb_m41"], __th_56)
    __th_58 = cons([sym("add-r"), 1, 1, 1], __th_57)
    __th_59 = cons([sym("add-i"), 7, 7, 3], __th_58)
    __th_60 = cons([sym("b"), ".Lr5a_jdb_c2"], __th_59)
    __th_61 = cons([sym("lbl"), ".Lr5a_jdb_m5"], __th_60)
    __th_62 = cons([sym("movz"), 2, 8, 0], __th_61)
    __th_63 = cons([sym("str-x"), 2, 31, 752], __th_62)
    __th_64 = cons([sym("cmp-i"), 7, 2], __th_63)
    __th_65 = cons([sym("bcond"), "hs", ".Lr5a_jdb_m5c"], __th_64)
    __th_66 = cons([sym("add-r-lsl"), 6, 19, 26, 4], __th_65)
    __th_67 = cons([sym("add-r-lsl"), 6, 6, 7, 3], __th_66)
    __th_68 = cons([sym("b"), ".Lr5a_jdb_y0"], __th_67)
    __th_69 = cons([sym("lbl"), ".Lr5a_jdb_m5c"], __th_68)
    __th_70 = cons([sym("add-r-lsl"), 6, 19, 26, 3], __th_69)
    __th_71 = cons([sym("add-r-lsl"), 6, 6, 1, 3], __th_70)
    __th_72 = cons([sym("cmp-i"), 7, 2], __th_71)
    __th_73 = cons([sym("bcond"), "eq", ".Lr5a_jdb_m51"], __th_72)
    __th_74 = cons([sym("add-r-lsl"), 6, 6, 1, 2], __th_73)
    __th_75 = cons([sym("lbl"), ".Lr5a_jdb_m51"], __th_74)
    __th_76 = cons([sym("ubfm"), 1, 1, 1, 63], __th_75)
    __th_77 = cons([sym("add-i"), 7, 7, 2], __th_76)
    __th_78 = cons([sym("b"), ".Lr5a_jdb_c2"], __th_77)
    __th_79 = cons([sym("lbl"), ".Lr5a_jdb_c"], __th_78)
    __th_80 = cons([sym("cbnz"), 9, ".Lr5a_jdb_cs"], __th_79)
    __th_81 = cons([sym("add-r-lsl"), 6, 19, 26, 3], __th_80)
    __th_82 = cons([sym("add-r-lsl"), 6, 6, 1, 4], __th_81)
    __th_83 = cons([sym("cmp-i"), 7, 4], __th_82)
    __th_84 = cons([sym("bcond"), "eq", ".Lr5a_jdb_cb"], __th_83)
    __th_85 = cons([sym("add-r-lsl"), 6, 6, 1, 2], __th_84)
    __th_86 = cons([sym("lbl"), ".Lr5a_jdb_cb"], __th_85)
    __th_87 = cons([sym("ubfm"), 1, 1, 1, 63], __th_86)
    __th_88 = cons([sym("movz"), 2, 8, 0], __th_87)
    __th_89 = cons([sym("str-x"), 2, 31, 752], __th_88)
    __th_90 = cons([sym("b"), ".Lr5a_jdb_c2"], __th_89)
    __th_91 = cons([sym("lbl"), ".Lr5a_jdb_cs"], __th_90)
    __th_92 = cons([sym("movz"), 10, 4, 0], __th_91)
    __th_93 = cons([sym("sub-r"), 10, 10, 9], __th_92)
    __th_94 = cons([sym("lslv"), 0, 26, 10], __th_93)
    __th_95 = cons([sym("add-r"), 6, 19, 0], __th_94)
    __th_96 = cons([sym("lslv"), 2, 1, 10], __th_95)
    __th_97 = cons([sym("add-r"), 6, 6, 2], __th_96)
    __th_98 = cons([sym("cmp-i"), 7, 4], __th_97)
    __th_99 = cons([sym("bcond"), "eq", ".Lr5a_jdb_cs1"], __th_98)
    __th_100 = cons([sym("add-r"), 6, 6, 1], __th_99)
    __th_101 = cons([sym("lbl"), ".Lr5a_jdb_cs1"], __th_100)
    __th_102 = cons([sym("movz"), 2, 1, 0], __th_101)
    __th_103 = cons([sym("lslv"), 2, 2, 10], __th_102)
    __th_104 = cons([sym("str-x"), 2, 31, 752], __th_103)
    __th_105 = cons([sym("add-r"), 1, 1, 1], __th_104)
    __th_106 = cons([sym("lbl"), ".Lr5a_jdb_c2"], __th_105)
    __th_107 = cons([sym("str-x"), 6, 31, 632], __th_106)
    __th_108 = cons([sym("str-x"), 1, 31, 640], __th_107)
    __th_109 = cons([sym("sub-i"), 7, 7, 3], __th_108)
    __th_110 = cons([sym("str-x"), 7, 31, 624], __th_109)
    __th_111 = cons([sym("add-i12"), 2, 21, 4], __th_110)
    __th_112 = cons([sym("add-i"), 2, 2, 256], __th_111)
    __th_113 = cons([sym("str-x"), 2, 31, 648], __th_112)
    __th_114 = cons([sym("add-i12"), 2, 21, 2], __th_113)
    __th_115 = cons([sym("str-x"), 2, 31, 656], __th_114)
    __th_116 = cons([sym("add-i12"), 2, 21, 4], __th_115)
    __th_117 = cons([sym("add-i"), 2, 2, 1536], __th_116)
    __th_118 = cons([sym("str-x"), 2, 31, 664], __th_117)
    return cons([sym("lbl"), ".Lr5a_jdb_go"], __th_118)

# In-register 4x4 s32 NEON transpose: (va,vb,vc,vd) -> transposed in place using scratch (t0,t1,t2,t3).
# local
def xa_r5a_trn4x4(acc, a, b, c, d, t0, t1, t2, t3):
    __th_1 = acc
    __th_2 = cons(xa_r4a_r3(1317021696, t0, a, b), __th_1)
    __th_3 = cons(xa_r4a_r3(1317038080, t1, a, b), __th_2)
    __th_4 = cons(xa_r4a_r3(1317021696, t2, c, d), __th_3)
    __th_5 = cons(xa_r4a_r3(1317038080, t3, c, d), __th_4)
    __th_6 = cons(xa_r4a_r3(1321216000, a, t0, t2), __th_5)
    __th_7 = cons(xa_r4a_r3(1321216000, b, t1, t3), __th_6)
    __th_8 = cons(xa_r4a_r3(1321232384, c, t0, t2), __th_7)
    return cons(xa_r4a_r3(1321232384, d, t1, t3), __th_8)

# Load 4x4 s32 quadrant from [sp+src+0,32,64,96], transpose via NEON trn1/trn2, store to [sp+dst+0,32,64,96].
# local
def xa_r5a_trn_quad(acc, src, dst):
    __th_1 = xa_r5a_trn4x4((
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    cons([sym("ldr-q"), 3, 31, (src + 96)], __th_4)
                            )(cons([sym("ldr-q"), 2, 31, (src + 64)], __th_3))
                    )(cons([sym("ldr-q"), 1, 31, (src + 32)], __th_2))
            )(cons([sym("ldr-q"), 0, 31, src], __th_1))
    )(acc), 0, 1, 2, 3, 4, 5, 6, 7)
    __th_2 = cons([sym("str-q"), 0, 31, dst], __th_1)
    __th_3 = cons([sym("str-q"), 1, 31, (dst + 32)], __th_2)
    __th_4 = cons([sym("str-q"), 2, 31, (dst + 64)], __th_3)
    return cons([sym("str-q"), 3, 31, (dst + 96)], __th_4)

# Emit NEON 4-row clamp-and-store for 8x8 IDCT (rows from [sp+off] cols 0..3 & [sp+off+128] cols 4..7 -> [x0], stride x1).
# local
def xa_r5a_idct_st8_half(acc, off):
    a0 = xa_r5a_trn4x4((
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    cons([sym("ldr-q"), 3, 31, (off + 96)], __th_4)
                            )(cons([sym("ldr-q"), 2, 31, (off + 64)], __th_3))
                    )(cons([sym("ldr-q"), 1, 31, (off + 32)], __th_2))
            )(cons([sym("ldr-q"), 0, 31, off], __th_1))
    )(acc), 0, 1, 2, 3, 4, 5, 6, 7)
    a1 = xa_r5a_trn4x4((
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    cons([sym("ldr-q"), 19, 31, (off + 224)], __th_4)
                            )(cons([sym("ldr-q"), 18, 31, (off + 192)], __th_3))
                    )(cons([sym("ldr-q"), 17, 31, (off + 160)], __th_2))
            )(cons([sym("ldr-q"), 16, 31, (off + 128)], __th_1))
    )(a0), 16, 17, 18, 19, 4, 5, 6, 7)
    row = (lambda a, lo, hi: (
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
                                                    (lambda __th_7: cons([sym("add-r"), 0, 0, 1], __th_7))(cons([sym("str-d"), 20, 0, 0], __th_6))
                                            )(cons(xa_r4a_r2(773924864, 20, 20), __th_5))
                                    )(cons(xa_r4a_r2(1314998272, 20, hi), __th_4))
                            )(cons(xa_r4a_r2(241256448, 20, lo), __th_3))
                    )(cons([sym("v-add"), sym("s4"), hi, hi, 27], __th_2))
            )(cons([sym("v-add"), sym("s4"), lo, lo, 27], __th_1))
    )(a))
    return row(row(row(row(a1, 0, 16), 1, 17), 2, 18), 3, 19)

# Emit NEON 4x4 IDCT clamp-and-store ([sp+0,32,64,96] -> [x0], stride x1, 4x str-s).
# local
def xa_r5a_idct_st4(acc):
    b0 = xa_r5a_trn4x4((
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    cons([sym("ldr-q"), 3, 31, 96], __th_4)
                            )(cons([sym("ldr-q"), 2, 31, 64], __th_3))
                    )(cons([sym("ldr-q"), 1, 31, 32], __th_2))
            )(cons([sym("ldr-q"), 0, 31, 0], __th_1))
    )(acc), 0, 1, 2, 3, 4, 5, 6, 7)
    r4 = (lambda a, vr: (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            cons([sym("add-r"), 0, 0, 1], __th_5)
                                    )(cons([sym("raw-u32"), 3170893844], __th_4))
                            )(cons(xa_r4a_r2(773924864, 20, 20), __th_3))
                    )(cons(xa_r4a_r2(241256448, 20, vr), __th_2))
            )(cons([sym("v-add"), sym("s4"), vr, vr, 27], __th_1))
    )(a))
    return r4(r4(r4(r4(b0, 0), 1), 2), 3)

# Emit NEON 8x8 u8 block load - 128 + transpose into [sp+256..511] (replaces 64-iter scalar load loop in flt 15!).
# local
def xa_r5a_jenc_ld8x8_neon(acc):
    half = (lambda a, dst0, dst4: (
        lambda a0:
            (
                lambda a1:
                    (
                        lambda a2:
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
                                                                                            cons([sym("str-q"), 19, 31, (dst4 + 96)], __th_8)
                                                                                    )(cons([sym("str-q"), 18, 31, (dst4 + 64)], __th_7))
                                                                            )(cons([sym("str-q"), 17, 31, (dst4 + 32)], __th_6))
                                                                    )(cons([sym("str-q"), 16, 31, dst4], __th_5))
                                                            )(cons([sym("str-q"), 3, 31, (dst0 + 96)], __th_4))
                                                    )(cons([sym("str-q"), 2, 31, (dst0 + 64)], __th_3))
                                            )(cons([sym("str-q"), 1, 31, (dst0 + 32)], __th_2))
                                    )(cons([sym("str-q"), 0, 31, dst0], __th_1))
                            )(a2)
                    )(xa_r5a_trn4x4(a1, 16, 17, 18, 19, 4, 5, 6, 7))
            )(xa_r5a_trn4x4(a0, 0, 1, 2, 3, 4, 5, 6, 7))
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
                                                                                                                                                                                                        cons(xa_r4a_r2(252748800, 3, 3), __th_24)
                                                                                                                                                                                                )(cons(xa_r4a_r2(252748800, 2, 2), __th_23))
                                                                                                                                                                                        )(cons(xa_r4a_r2(252748800, 1, 1), __th_22))
                                                                                                                                                                                )(cons(xa_r4a_r2(252748800, 0, 0), __th_21))
                                                                                                                                                                        )(cons(xa_r4a_r2(1326490624, 19, 3), __th_20))
                                                                                                                                                                )(cons(xa_r4a_r2(1326490624, 18, 2), __th_19))
                                                                                                                                                        )(cons(xa_r4a_r2(1326490624, 17, 1), __th_18))
                                                                                                                                                )(cons(xa_r4a_r2(1326490624, 16, 0), __th_17))
                                                                                                                                        )(cons([sym("v-sub"), sym("h8"), 3, 3, 26], __th_16))
                                                                                                                                )(cons([sym("v-sub"), sym("h8"), 2, 2, 26], __th_15))
                                                                                                                        )(cons([sym("v-sub"), sym("h8"), 1, 1, 26], __th_14))
                                                                                                                )(cons([sym("v-sub"), sym("h8"), 0, 0, 26], __th_13))
                                                                                                        )(cons(xa_r4a_r2(789095424, 3, 3), __th_12))
                                                                                                )(cons(xa_r4a_r2(789095424, 2, 2), __th_11))
                                                                                        )(cons(xa_r4a_r2(789095424, 1, 1), __th_10))
                                                                                )(cons(xa_r4a_r2(789095424, 0, 0), __th_9))
                                                                        )(cons([sym("add-r"), 6, 6, 8], __th_8))
                                                                )(cons([sym("ldr-d"), 3, 6, 0], __th_7))
                                                        )(cons([sym("add-r"), 6, 6, 8], __th_6))
                                                )(cons([sym("ldr-d"), 2, 6, 0], __th_5))
                                        )(cons([sym("add-r"), 6, 6, 8], __th_4))
                                )(cons([sym("ldr-d"), 1, 6, 0], __th_3))
                        )(cons([sym("add-r"), 6, 6, 8], __th_2))
                )(cons([sym("ldr-d"), 0, 6, 0], __th_1))
        )(a)))
    return half(half((
        lambda __th_1:
            (
                lambda __th_2:
                    cons(xa_r4a_r2(1308756992, 26, 10), __th_2)
            )(cons([sym("movz"), 10, 128, 0], __th_1))
    )(acc), 256, 384), 272, 400)

# Emit AArch64 NEON `flt 16` Baseline JPEG MCU-row decoder (modes 0..3=4:2:0, 4=4:4:4, 5=4:2:2, 6=Gray, 7..9=4:4:4 scaled).
# local
def xa_r5a_jdec_row_onto(acc):
    a0 = xa_r5a_jdec_blk_addr((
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
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            cons([sym("str-x"), 0, 31, 616], __th_59)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("movz"), 0, 0, 0], __th_58))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("str-x"), 0, 31, 584], __th_57))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-x"), 0, 31, 608], __th_56))
                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("str-x"), 0, 31, 576], __th_55))
                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-x"), 0, 31, 600], __th_54))
                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("str-x"), 0, 31, 568], __th_53))
                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-x"), 0, 31, 592], __th_52))
                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("str-x"), 25, 31, 560], __th_51))
                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("str-x"), 24, 31, 552], __th_50))
                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("str-x"), 22, 31, 544], __th_49))
                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("bcond"), "hs", ".Lr5a_jd_ok"], __th_48))
                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("cmp-r"), 26, 1], __th_47))
                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-x"), 1, 31, 520], __th_46))
                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr5a_jdm_lp"], __th_45))
                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("movz"), 26, 0, 0], __th_44))
                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("sub-i"), 23, 0, 4], __th_43))
                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("str-x"), 0, 31, 536], __th_42))
                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-r"), 0, 20, 0], __th_41))
                                                                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-x"), 0, 8, 56], __th_40))
                                                                                                                                                                                                                                                                                                                            )(cons([sym("str-x"), 0, 31, 608], __th_39))
                                                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-x"), 0, 8, 40], __th_38))
                                                                                                                                                                                                                                                                                                            )(cons([sym("str-x"), 0, 31, 600], __th_37))
                                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-x"), 0, 8, 32], __th_36))
                                                                                                                                                                                                                                                                                            )(cons([sym("str-x"), 0, 31, 592], __th_35))
                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-x"), 0, 8, 24], __th_34))
                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr5a_jdi_dn"], __th_33))
                                                                                                                                                                                                                                                                    )(cons([sym("lslv"), 24, 24, 1], __th_32))
                                                                                                                                                                                                                                                            )(cons([sym("sub-r"), 1, 1, 25], __th_31))
                                                                                                                                                                                                                                                    )(cons([sym("movz"), 1, 64, 0], __th_30))
                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr5a_jdi_sh"], __th_29))
                                                                                                                                                                                                                                    )(cons([sym("b"), ".Lr5a_jdi_dn"], __th_28))
                                                                                                                                                                                                                            )(cons([sym("movz"), 24, 0, 0], __th_27))
                                                                                                                                                                                                                    )(cons([sym("cbnz"), 25, ".Lr5a_jdi_sh"], __th_26))
                                                                                                                                                                                                            )(cons([sym("ldr-x"), 25, 8, 16], __th_25))
                                                                                                                                                                                                    )(cons([sym("ldr-x"), 24, 8, 8], __th_24))
                                                                                                                                                                                            )(cons([sym("add-r"), 22, 20, 22], __th_23))
                                                                                                                                                                                    )(cons([sym("ldr-x"), 22, 8, 0], __th_22))
                                                                                                                                                                            )(cons([sym("str-x"), 8, 31, 528], __th_21))
                                                                                                                                                                    )(cons([sym("add-r"), 8, 19, 4], __th_20))
                                                                                                                                                            )(cons([sym("str-x"), 0, 31, 520], __th_19))
                                                                                                                                                    )(cons([sym("ubfm"), 0, 15, 28, 51], __th_18))
                                                                                                                                            )(cons([sym("str-x"), 0, 31, 512], __th_17))
                                                                                                                                    )(cons([sym("ubfm"), 0, 15, 4, 27], __th_16))
                                                                                                                            )(cons([sym("str-x"), 0, 31, 744], __th_15))
                                                                                                                    )(cons([sym("ubfm"), 0, 15, 0, 3], __th_14))
                                                                                                            )(cons([sym("mov-rr"), 21, 3], __th_13))
                                                                                                    )(cons([sym("mov-rr"), 20, 2], __th_12))
                                                                                            )(cons([sym("mov-rr"), 19, 1], __th_11))
                                                                                    )(cons([sym("str-x"), 26, 31, 736], __th_10))
                                                                            )(cons([sym("str-x"), 25, 31, 728], __th_9))
                                                                    )(cons([sym("str-x"), 24, 31, 720], __th_8))
                                                            )(cons([sym("str-x"), 23, 31, 712], __th_7))
                                                    )(cons([sym("str-x"), 22, 31, 704], __th_6))
                                            )(cons([sym("str-x"), 21, 31, 696], __th_5))
                                    )(cons([sym("str-x"), 20, 31, 688], __th_4))
                            )(cons([sym("str-x"), 19, 31, 680], __th_3))
                    )(cons([sym("sub-i"), 31, 31, 768], __th_2))
            )(cons([sym("lbl"), ".Lr5a_jdec_row"], __th_1))
    )(acc))
    a1 = xa_r5a_jdec_huff(a0)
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
                                                                                                                                                                                                                                                                                                                                                                                                                                                                            cons([sym("bcond"), "eq", ".Lr5a_jdi_2"], __th_57)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("cmp-i"), 7, 2], __th_56))
                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("bcond"), "eq", ".Lr5a_jdi_4"], __th_55))
                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("cmp-i"), 7, 4], __th_54))
                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("ldr-x"), 7, 31, 752], __th_53))
                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("bcond"), "hi", ".Lr5a_jd_rb"], __th_52))
                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("cmp-i"), 11, 2047], __th_51))
                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("add-i"), 11, 0, 1024], __th_50))
                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("ldr-x"), 0, 31, 672], __th_49))
                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr5a_jdi_fl"], __th_48))
                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("b"), ".Lr5a_jdb_nx"], __th_47))
                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("cbnz"), 7, ".Lr5a_jdc_st"], __th_46))
                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("sub-i"), 7, 7, 1], __th_45))
                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("add-r"), 6, 6, 1], __th_44))
                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("str-d"), 0, 6, 0], __th_43))
                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr5a_jdc_st"], __th_42))
                                                                                                                                                                                                                                                                                                                                            )(cons([sym("b"), ".Lr5a_jdb_nx"], __th_41))
                                                                                                                                                                                                                                                                                                                                    )(cons([sym("str-w"), 0, 6, 0], __th_40))
                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-r"), 6, 6, 1], __th_39))
                                                                                                                                                                                                                                                                                                                    )(cons([sym("str-w"), 0, 6, 0], __th_38))
                                                                                                                                                                                                                                                                                                            )(cons([sym("add-r"), 6, 6, 1], __th_37))
                                                                                                                                                                                                                                                                                                    )(cons([sym("str-w"), 0, 6, 0], __th_36))
                                                                                                                                                                                                                                                                                            )(cons([sym("add-r"), 6, 6, 1], __th_35))
                                                                                                                                                                                                                                                                                    )(cons([sym("str-w"), 0, 6, 0], __th_34))
                                                                                                                                                                                                                                                                            )(cons([sym("orr-r-lsl"), 0, 0, 0, 16], __th_33))
                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr5a_jdc_s4"], __th_32))
                                                                                                                                                                                                                                                            )(cons([sym("b"), ".Lr5a_jdb_nx"], __th_31))
                                                                                                                                                                                                                                                    )(cons([sym("str-h"), 0, 6, 0], __th_30))
                                                                                                                                                                                                                                            )(cons([sym("add-r"), 6, 6, 1], __th_29))
                                                                                                                                                                                                                                    )(cons([sym("str-h"), 0, 6, 0], __th_28))
                                                                                                                                                                                                                            )(cons([sym("bcond"), "ne", ".Lr5a_jdc_s4"], __th_27))
                                                                                                                                                                                                                    )(cons([sym("cmp-i"), 7, 2], __th_26))
                                                                                                                                                                                                            )(cons([sym("orr-r-lsl"), 0, 0, 0, 8], __th_25))
                                                                                                                                                                                                    )(cons([sym("bcond"), "eq", ".Lr5a_jdc_st"], __th_24))
                                                                                                                                                                                            )(cons([sym("cmp-i"), 7, 8], __th_23))
                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr5a_jdc_s2"], __th_22))
                                                                                                                                                                            )(cons([sym("b"), ".Lr5a_jdb_nx"], __th_21))
                                                                                                                                                                    )(cons([sym("str-b"), 0, 6, 0], __th_20))
                                                                                                                                                            )(cons([sym("bcond"), "ne", ".Lr5a_jdc_s2"], __th_19))
                                                                                                                                                    )(cons([sym("cmp-i"), 7, 1], __th_18))
                                                                                                                                            )(cons([sym("ldr-x"), 7, 31, 752], __th_17))
                                                                                                                                    )(cons([sym("ldr-x"), 1, 31, 640], __th_16))
                                                                                                                            )(cons([sym("ldr-x"), 6, 31, 632], __th_15))
                                                                                                                    )(cons(xa_r4a_r2(1308691456, 0, 0), __th_14))
                                                                                                            )(cons([sym("lbl"), ".Lr5a_jdc_hi"], __th_13))
                                                                                                    )(cons([sym("movz"), 0, 255, 0], __th_12))
                                                                                            )(cons([sym("bcond"), "le", ".Lr5a_jdc_hi"], __th_11))
                                                                                    )(cons([sym("cmp-i"), 0, 255], __th_10))
                                                                            )(cons([sym("lbl"), ".Lr5a_jdc_lo"], __th_9))
                                                                    )(cons([sym("movz"), 0, 0, 0], __th_8))
                                                            )(cons([sym("bcond"), "ge", ".Lr5a_jdc_lo"], __th_7))
                                                    )(cons([sym("cmp-i"), 0, 0], __th_6))
                                            )(cons([sym("add-i"), 0, 0, 128], __th_5))
                                    )(cons([sym("sbfm"), 0, 0, 3, 63], __th_4))
                            )(cons([sym("add-i"), 0, 0, 4], __th_3))
                    )(cons([sym("ldr-x"), 0, 31, 672], __th_2))
            )(cons([sym("cbnz"), 17, ".Lr5a_jdi_fl"], __th_1))
    )(a1)
    a3 = xa_r5a_idct2_pass_onto(
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        cons([sym("lbl"), ".Lr5a_jdi_2"], __th_2)
                )(cons([sym("b"), ".Lr5a_jitr0"], __th_1))
        )(xa_r5a_idct4_pass_onto(
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                cons([sym("lbl"), ".Lr5a_jdi_4"], __th_2)
                        )(cons([sym("b"), ".Lr5a_jitr0"], __th_1))
                )(xa_r5a_idct_pass_onto(a2, ".Lr5a_jip1", 256, 0, 1024, 11)),
                ".Lr5a_j4p1",
                32,
                2048,
                12
            )),
        ".Lr5a_j2p1",
        32,
        4096,
        13
    )
    a4 = xa_r5a_trn_quad(xa_r5a_trn_quad((
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    cons([sym("bcond"), "eq", ".Lr5a_jdi_2b"], __th_4)
                            )(cons([sym("cmp-i"), 14, 2], __th_3))
                    )(cons([sym("bcond"), "eq", ".Lr5a_jdi_4b"], __th_2))
            )(cons([sym("cmp-i"), 14, 4], __th_1))
    )(xa_r5a_trn_quad(xa_r5a_trn_quad((
            lambda __th_1:
                (
                    lambda __th_2:
                        cons([sym("ldr-x"), 14, 31, 752], __th_2)
                )(cons([sym("lbl"), ".Lr5a_jitr0"], __th_1))
        )(a3), 0, 256), 16, 384)), 128, 272), 144, 400)
    a5 = xa_r5a_idct2_pass_onto(
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        cons([sym("lbl"), ".Lr5a_jdi_2b"], __th_2)
                )(cons([sym("b"), ".Lr5a_jist0"], __th_1))
        )(xa_r5a_idct4_pass_onto(
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                cons([sym("lbl"), ".Lr5a_jdi_4b"], __th_2)
                        )(cons([sym("b"), ".Lr5a_jist0"], __th_1))
                )(xa_r5a_idct_pass_onto(a4, ".Lr5a_jip2", 256, 0, 131072, 18)),
                ".Lr5a_j4p2",
                16,
                262144,
                19
            )),
        ".Lr5a_j2p2",
        16,
        524288,
        20
    )
    __th_1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    cons([sym("lbl"), ".Lr5a_jist4"], __th_2)
            )(cons([sym("b"), ".Lr5a_jdb_nx"], __th_1))
    )(xa_r5a_idct_st8_half(xa_r5a_idct_st8_half((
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
                                                                                cons([sym("bcond"), "eq", ".Lr5a_jist2"], __th_9)
                                                                        )(cons([sym("cmp-i"), 14, 2], __th_8))
                                                                )(cons([sym("bcond"), "eq", ".Lr5a_jist4"], __th_7))
                                                        )(cons([sym("cmp-i"), 14, 4], __th_6))
                                                )(cons([sym("ldr-x"), 14, 31, 752], __th_5))
                                        )(cons([sym("ldr-x"), 1, 31, 640], __th_4))
                                )(cons([sym("ldr-x"), 0, 31, 632], __th_3))
                        )(xa_r5a_dup_s4(27, 128, __th_2))
                )(cons([sym("lbl"), ".Lr5a_jist0"], __th_1))
        )(a5), 0), 16))
    __th_2 = xa_r5a_idct_st4(__th_1)
    __th_3 = cons([sym("b"), ".Lr5a_jdb_nx"], __th_2)
    __th_4 = cons([sym("lbl"), ".Lr5a_jist2"], __th_3)
    __th_5 = cons([sym("ldr-q"), 0, 31, 0], __th_4)
    __th_6 = cons([sym("ldr-q"), 1, 31, 32], __th_5)
    __th_7 = cons(xa_r4a_r3(1317021696, 2, 0, 1), __th_6)
    __th_8 = cons(xa_r4a_r3(1317038080, 3, 0, 1), __th_7)
    __th_9 = cons([sym("v-add"), sym("s4"), 2, 2, 27], __th_8)
    __th_10 = cons([sym("v-add"), sym("s4"), 3, 3, 27], __th_9)
    __th_11 = cons(xa_r4a_r2(241256448, 20, 2), __th_10)
    __th_12 = cons(xa_r4a_r2(1314998272, 20, 3), __th_11)
    __th_13 = cons(xa_r4a_r2(773924864, 20, 20), __th_12)
    __th_14 = cons([sym("str-d"), 20, 31, 0], __th_13)
    __th_15 = cons([sym("ldr-h"), 10, 31, 0], __th_14)
    __th_16 = cons([sym("str-h"), 10, 0, 0], __th_15)
    __th_17 = cons([sym("add-r"), 0, 0, 1], __th_16)
    __th_18 = cons([sym("ldr-h"), 10, 31, 4], __th_17)
    __th_19 = cons([sym("str-h"), 10, 0, 0], __th_18)
    __th_20 = cons([sym("lbl"), ".Lr5a_jdb_nx"], __th_19)
    __th_21 = cons([sym("ldr-x"), 9, 31, 744], __th_20)
    __th_22 = cons([sym("movz"), 0, 6, 0], __th_21)
    __th_23 = cons([sym("cmp-i"), 9, 4], __th_22)
    __th_24 = cons([sym("bcond"), "lo", ".Lr5a_jdb_n2"], __th_23)
    __th_25 = cons([sym("movz"), 0, 3, 0], __th_24)
    __th_26 = cons([sym("cmp-i"), 9, 5], __th_25)
    __th_27 = cons([sym("bcond"), "ne", ".Lr5a_jdb_n1"], __th_26)
    __th_28 = cons([sym("movz"), 0, 4, 0], __th_27)
    __th_29 = cons([sym("b"), ".Lr5a_jdb_n2"], __th_28)
    __th_30 = cons([sym("lbl"), ".Lr5a_jdb_n1"], __th_29)
    __th_31 = cons([sym("cmp-i"), 9, 6], __th_30)
    __th_32 = cons([sym("bcond"), "ne", ".Lr5a_jdb_n2"], __th_31)
    __th_33 = cons([sym("movz"), 0, 1, 0], __th_32)
    __th_34 = cons([sym("lbl"), ".Lr5a_jdb_n2"], __th_33)
    __th_35 = cons([sym("ldr-x"), 7, 31, 616], __th_34)
    __th_36 = cons([sym("add-i"), 7, 7, 1], __th_35)
    __th_37 = cons([sym("str-x"), 7, 31, 616], __th_36)
    __th_38 = cons([sym("cmp-r"), 7, 0], __th_37)
    __th_39 = cons([sym("bcond"), "lo", ".Lr5a_jdb_lp"], __th_38)
    __th_40 = cons([sym("add-i"), 26, 26, 1], __th_39)
    __th_41 = cons([sym("b"), ".Lr5a_jdm_lp"], __th_40)
    __th_42 = cons([sym("lbl"), ".Lr5a_jd_rb"], __th_41)
    __th_43 = cons([sym("ldr-x"), 22, 31, 544], __th_42)
    __th_44 = cons([sym("ldr-x"), 24, 31, 552], __th_43)
    __th_45 = cons([sym("ldr-x"), 25, 31, 560], __th_44)
    __th_46 = cons([sym("ldr-x"), 0, 31, 568], __th_45)
    __th_47 = cons([sym("str-x"), 0, 31, 592], __th_46)
    __th_48 = cons([sym("ldr-x"), 0, 31, 576], __th_47)
    __th_49 = cons([sym("str-x"), 0, 31, 600], __th_48)
    __th_50 = cons([sym("ldr-x"), 0, 31, 584], __th_49)
    __th_51 = cons([sym("str-x"), 0, 31, 608], __th_50)
    __th_52 = cons([sym("movz"), 7, 1, 0], __th_51)
    __th_53 = cons([sym("b"), ".Lr5a_jd_fn"], __th_52)
    __th_54 = cons([sym("lbl"), ".Lr5a_jd_ok"], __th_53)
    __th_55 = cons([sym("movz"), 7, 0, 0], __th_54)
    __th_56 = cons([sym("lbl"), ".Lr5a_jd_fn"], __th_55)
    __th_57 = cons([sym("cbnz"), 25, ".Lr5a_jdo_sh"], __th_56)
    __th_58 = cons([sym("movz"), 24, 0, 0], __th_57)
    __th_59 = cons([sym("b"), ".Lr5a_jdo_dn"], __th_58)
    __th_60 = cons([sym("lbl"), ".Lr5a_jdo_sh"], __th_59)
    __th_61 = cons([sym("movz"), 1, 64, 0], __th_60)
    __th_62 = cons([sym("sub-r"), 1, 1, 25], __th_61)
    __th_63 = cons([sym("lsrv"), 24, 24, 1], __th_62)
    __th_64 = cons([sym("lbl"), ".Lr5a_jdo_dn"], __th_63)
    __th_65 = cons([sym("ldr-x"), 8, 31, 528], __th_64)
    __th_66 = cons([sym("sub-r"), 22, 22, 20], __th_65)
    __th_67 = cons([sym("str-x"), 22, 8, 0], __th_66)
    __th_68 = cons([sym("str-x"), 24, 8, 8], __th_67)
    __th_69 = cons([sym("str-x"), 25, 8, 16], __th_68)
    __th_70 = cons([sym("ldr-x"), 0, 31, 592], __th_69)
    __th_71 = cons([sym("str-x"), 0, 8, 24], __th_70)
    __th_72 = cons([sym("ldr-x"), 0, 31, 600], __th_71)
    __th_73 = cons([sym("str-x"), 0, 8, 32], __th_72)
    __th_74 = cons([sym("ldr-x"), 0, 31, 608], __th_73)
    __th_75 = cons([sym("str-x"), 0, 8, 40], __th_74)
    __th_76 = cons([sym("str-x"), 26, 8, 48], __th_75)
    __th_77 = cons([sym("str-x"), 7, 8, 56], __th_76)
    __th_78 = cons([sym("ldr-x"), 19, 31, 680], __th_77)
    __th_79 = cons([sym("ldr-x"), 20, 31, 688], __th_78)
    __th_80 = cons([sym("ldr-x"), 21, 31, 696], __th_79)
    __th_81 = cons([sym("ldr-x"), 22, 31, 704], __th_80)
    __th_82 = cons([sym("ldr-x"), 23, 31, 712], __th_81)
    __th_83 = cons([sym("ldr-x"), 24, 31, 720], __th_82)
    __th_84 = cons([sym("ldr-x"), 25, 31, 728], __th_83)
    __th_85 = cons([sym("ldr-x"), 26, 31, 736], __th_84)
    __th_86 = cons([sym("add-i"), 31, 31, 768], __th_85)
    __th_87 = cons([sym("movz"), 0, 1, 0], __th_86)
    return cons([sym("b"), ".Lr5a_jd_r"], __th_87)

# Emit inline NEON 16x16 RGB24 -> 384B L1 stack [sp+640..1023] (Y[256]|Cb[64]|Cr[64]) for flt 15 mode=11.
# local
def xa_r5a_jenc_rgb16(acc):
    __th_1 = acc
    __th_2 = xa_r5a_hoist_rgb_ycc(__th_1)
    __th_3 = cons([sym("add-r-lsl"), 6, 26, 26, 1], __th_2)
    __th_4 = cons([sym("add-r-lsl"), 6, 20, 6, 4], __th_3)
    __th_5 = cons([sym("ldr-x"), 8, 31, 1032], __th_4)
    __th_6 = cons([sym("add-i"), 9, 31, 640], __th_5)
    __th_7 = cons([sym("add-i"), 10, 31, 896], __th_6)
    __th_8 = cons([sym("add-i"), 11, 31, 960], __th_7)
    __th_9 = cons([sym("movz"), 12, 8, 0], __th_8)
    __th_10 = cons([sym("lbl"), ".Lr5a_r16lp"], __th_9)
    __th_11 = cons([sym("raw-u32"), 1279279296], __th_10)
    __th_12 = xa_r5a_ycc_row8(None, 16, __th_11)
    __th_13 = xa_r5a_ycc_row8(True, 16, __th_12)
    __th_14 = cons([sym("str-q"), 6, 9, 0], __th_13)
    __th_15 = cons([sym("str-q"), 7, 31, 0], __th_14)
    __th_16 = cons([sym("add-r"), 6, 6, 8], __th_15)
    __th_17 = cons([sym("raw-u32"), 1279279296], __th_16)
    __th_18 = xa_r5a_ycc_row8(None, 48, __th_17)
    __th_19 = xa_r5a_ycc_row8(True, 48, __th_18)
    __th_20 = cons([sym("str-q"), 6, 9, 16], __th_19)
    __th_21 = cons([sym("str-q"), 7, 31, 32], __th_20)
    __th_22 = cons([sym("add-r"), 6, 6, 8], __th_21)
    __th_23 = cons([sym("add-i"), 9, 9, 32], __th_22)
    __th_24 = cons([sym("movz"), 13, 0, 0], __th_23)
    __th_25 = cons([sym("lbl"), ".Lr5a_r16c"], __th_24)
    __th_26 = cons([sym("add-i"), 14, 31, 0], __th_25)
    __th_27 = cons([sym("add-r-lsl"), 14, 14, 13, 1], __th_26)
    __th_28 = cons([sym("ldr-b"), 0, 14, 0], __th_27)
    __th_29 = cons([sym("ldr-b"), 1, 14, 1], __th_28)
    __th_30 = cons([sym("add-r"), 0, 0, 1], __th_29)
    __th_31 = cons([sym("ldr-b"), 1, 14, 32], __th_30)
    __th_32 = cons([sym("add-r"), 0, 0, 1], __th_31)
    __th_33 = cons([sym("ldr-b"), 1, 14, 33], __th_32)
    __th_34 = cons([sym("add-r"), 0, 0, 1], __th_33)
    __th_35 = cons([sym("ubfm"), 1, 13, 0, 0], __th_34)
    __th_36 = cons([sym("add-i"), 1, 1, 1], __th_35)
    __th_37 = cons([sym("add-r"), 0, 0, 1], __th_36)
    __th_38 = cons([sym("ubfm"), 0, 0, 2, 63], __th_37)
    __th_39 = cons([sym("str-rb"), 0, 10, 13, 0], __th_38)
    __th_40 = cons([sym("ldr-b"), 0, 14, 16], __th_39)
    __th_41 = cons([sym("ldr-b"), 1, 14, 17], __th_40)
    __th_42 = cons([sym("add-r"), 0, 0, 1], __th_41)
    __th_43 = cons([sym("ldr-b"), 1, 14, 48], __th_42)
    __th_44 = cons([sym("add-r"), 0, 0, 1], __th_43)
    __th_45 = cons([sym("ldr-b"), 1, 14, 49], __th_44)
    __th_46 = cons([sym("add-r"), 0, 0, 1], __th_45)
    __th_47 = cons([sym("ubfm"), 1, 13, 0, 0], __th_46)
    __th_48 = cons([sym("add-i"), 1, 1, 1], __th_47)
    __th_49 = cons([sym("add-r"), 0, 0, 1], __th_48)
    __th_50 = cons([sym("ubfm"), 0, 0, 2, 63], __th_49)
    __th_51 = cons([sym("str-rb"), 0, 11, 13, 0], __th_50)
    __th_52 = cons([sym("add-i"), 13, 13, 1], __th_51)
    __th_53 = cons([sym("cmp-i"), 13, 8], __th_52)
    __th_54 = cons([sym("bcond"), "lo", ".Lr5a_r16c"], __th_53)
    __th_55 = cons([sym("add-i"), 10, 10, 8], __th_54)
    __th_56 = cons([sym("add-i"), 11, 11, 8], __th_55)
    __th_57 = cons([sym("sub-i"), 12, 12, 1], __th_56)
    __th_58 = cons([sym("cbnz"), 12, ".Lr5a_r16lp"], __th_57)
    return cons([sym("b"), ".Lr5a_je_nrgb"], __th_58)

# Emit inline NEON 8x8 RGB24 -> 192B L1 stack [sp+640..831] (Y[64]|Cb[64]|Cr[64]) for flt 15 mode=13 (exact 24B/row ld3!).
# local
def xa_r5a_jenc_rgb8(acc):
    __th_1 = acc
    __th_2 = cons([sym("lbl"), ".Lr5a_je_rgb8"], __th_1)
    __th_3 = xa_r5a_hoist_rgb_ycc(__th_2)
    __th_4 = cons([sym("add-r-lsl"), 6, 26, 26, 1], __th_3)
    __th_5 = cons([sym("add-r-lsl"), 6, 20, 6, 3], __th_4)
    __th_6 = cons([sym("ldr-x"), 8, 31, 1032], __th_5)
    __th_7 = cons([sym("add-i"), 9, 31, 640], __th_6)
    __th_8 = cons([sym("add-i"), 10, 31, 704], __th_7)
    __th_9 = cons([sym("add-i"), 11, 31, 768], __th_8)
    __th_10 = cons([sym("movz"), 12, 8, 0], __th_9)
    __th_11 = cons([sym("lbl"), ".Lr5a_r8lp"], __th_10)
    __th_12 = cons([sym("raw-u32"), 205537472], __th_11)
    __th_13 = cons(xa_r4a_r2(789095424, 3, 0), __th_12)
    __th_14 = cons(xa_r4a_r2(789095424, 4, 1), __th_13)
    __th_15 = cons(xa_r4a_r2(789095424, 5, 2), __th_14)
    __th_16 = xa_r5a_ycc4_half(None, __th_15)
    __th_17 = xa_r5a_ycc4_half(True, __th_16)
    __th_18 = cons(xa_r4a_r2(773924864, 6, 28), __th_17)
    __th_19 = cons([sym("str-d"), 6, 9, 0], __th_18)
    __th_20 = cons(xa_r4a_r2(773924864, 7, 29), __th_19)
    __th_21 = cons([sym("str-d"), 7, 10, 0], __th_20)
    __th_22 = cons(xa_r4a_r2(773924864, 3, 30), __th_21)
    __th_23 = cons([sym("str-d"), 3, 11, 0], __th_22)
    __th_24 = cons([sym("add-r"), 6, 6, 8], __th_23)
    __th_25 = cons([sym("add-i"), 9, 9, 8], __th_24)
    __th_26 = cons([sym("add-i"), 10, 10, 8], __th_25)
    __th_27 = cons([sym("add-i"), 11, 11, 8], __th_26)
    __th_28 = cons([sym("sub-i"), 12, 12, 1], __th_27)
    __th_29 = cons([sym("cbnz"), 12, ".Lr5a_r8lp"], __th_28)
    return cons([sym("b"), ".Lr5a_je_nrgb"], __th_29)

# Emit 4-wide NEON quantization + early-exit zigzag scatter for 64 FDCT s32 coeffs at [sp+0..255] -> [sp+512..639] + x27.
# local
def xa_r5a_jenc_quant_neon(acc):
    __th_1 = acc
    __th_2 = cons([sym("ldr-x"), 0, 31, 1064], __th_1)
    __th_3 = cons([sym("mov-rr"), 10, 21], __th_2)
    __th_4 = cons([sym("cbz"), 0, ".Lr5a_jeq_y"], __th_3)
    __th_5 = cons([sym("add-i"), 10, 10, 384], __th_4)
    __th_6 = cons([sym("lbl"), ".Lr5a_jeq_y"], __th_5)
    __th_7 = cons([sym("add-i"), 8, 21, 1600], __th_6)
    __th_8 = cons([sym("add-i"), 9, 31, 512], __th_7)
    __th_9 = cons([sym("add-i"), 7, 31, 0], __th_8)
    __th_10 = cons([sym("movz"), 15, 1, 0], __th_9)
    __th_11 = cons([sym("movz"), 27, 0, 0], __th_10)
    __th_12 = cons([sym("movz"), 6, 0, 0], __th_11)
    __th_13 = cons([sym("lbl"), ".Lr5a_jeq_lp"], __th_12)
    __th_14 = cons([sym("ldr-q"), 0, 7, 0], __th_13)
    __th_15 = cons([sym("add-r-lsl"), 11, 10, 6, 1], __th_14)
    __th_16 = cons([sym("ldr-d"), 2, 11, 0], __th_15)
    __th_17 = cons([sym("ldr-d"), 3, 11, 128], __th_16)
    __th_18 = cons([sym("ldr-d"), 4, 11, 256], __th_17)
    __th_19 = cons(xa_r4a_r2(789619712, 2, 2), __th_18)
    __th_20 = cons(xa_r4a_r2(789619712, 3, 3), __th_19)
    __th_21 = cons(xa_r4a_r2(789619712, 4, 4), __th_20)
    __th_22 = cons([sym("v-sshr"), sym("s4"), 5, 0, 31], __th_21)
    __th_23 = cons([sym("v-eor"), sym("b16"), 1, 0, 5], __th_22)
    __th_24 = cons([sym("v-sub"), sym("s4"), 1, 1, 5], __th_23)
    __th_25 = cons([sym("v-add"), sym("s4"), 1, 1, 2], __th_24)
    __th_26 = cons([sym("v-ushr"), sym("s4"), 1, 1, 1], __th_25)
    __th_27 = cons([sym("v-mul"), sym("s4"), 1, 1, 3], __th_26)
    __th_28 = cons([sym("v-ushr"), sym("s4"), 1, 1, 16], __th_27)
    __th_29 = cons([sym("v-mul"), sym("s4"), 1, 1, 4], __th_28)
    __th_30 = cons([sym("v-ushr"), sym("s4"), 1, 1, 16], __th_29)
    __th_31 = cons([sym("v-eor"), sym("b16"), 1, 1, 5], __th_30)
    __th_32 = cons([sym("v-sub"), sym("s4"), 1, 1, 5], __th_31)
    __th_33 = cons(xa_r4a_r2(241248256, 1, 1), __th_32)
    __th_34 = cons([sym("fmov-xd"), 0, 1], __th_33)
    __th_35 = cons([sym("cbz"), 0, ".Lr5a_jeq_nx"], __th_34)
    __th_36 = cons([sym("mov-rr"), 11, 6], __th_35)
    __th_37 = cons([sym("lbl"), ".Lr5a_jeq_sc"], __th_36)
    __th_38 = cons([sym("ubfm"), 1, 0, 0, 15], __th_37)
    __th_39 = cons([sym("cbz"), 1, ".Lr5a_jeq_sn"], __th_38)
    __th_40 = cons([sym("ldr-rb"), 12, 8, 11, 0], __th_39)
    __th_41 = cons([sym("str-rh"), 1, 9, 12, 1], __th_40)
    __th_42 = cons([sym("lslv"), 14, 15, 12], __th_41)
    __th_43 = cons([sym("orr-r"), 27, 27, 14], __th_42)
    __th_44 = cons([sym("lbl"), ".Lr5a_jeq_sn"], __th_43)
    __th_45 = cons([sym("ubfm"), 0, 0, 16, 63], __th_44)
    __th_46 = cons([sym("add-i"), 11, 11, 1], __th_45)
    __th_47 = cons([sym("cbnz"), 0, ".Lr5a_jeq_sc"], __th_46)
    __th_48 = cons([sym("lbl"), ".Lr5a_jeq_nx"], __th_47)
    __th_49 = cons([sym("add-i"), 7, 7, 16], __th_48)
    __th_50 = cons([sym("add-i"), 6, 6, 4], __th_49)
    __th_51 = cons([sym("cmp-i"), 6, 64], __th_50)
    return cons([sym("bcond"), "lo", ".Lr5a_jeq_lp"], __th_51)

# Emit AArch64 Pass-1 Opt-Huffman u32 tokens + histogram increments (modes 4/5/15) with branchless sign-magnitude.
# local
def xa_r5a_jenc_tok(acc):
    __th_1 = acc
    __th_2 = cons([sym("lbl"), ".Lr5a_je_tok"], __th_1)
    __th_3 = cons([sym("add-i"), 12, 19, 64], __th_2)
    __th_4 = cons([sym("movz"), 0, 0, 0], __th_3)
    __th_5 = cons([sym("ubfm"), 11, 27, 0, 0], __th_4)
    __th_6 = cons([sym("cbz"), 11, ".Lr5a_jt_dcz"], __th_5)
    __th_7 = cons([sym("ldr-h"), 0, 31, 512], __th_6)
    __th_8 = cons([sym("sbfm"), 0, 0, 0, 15], __th_7)
    __th_9 = cons([sym("lbl"), ".Lr5a_jt_dcz"], __th_8)
    __th_10 = cons([sym("ldr-x"), 7, 31, 1064], __th_9)
    __th_11 = cons([sym("add-i"), 11, 31, 1072], __th_10)
    __th_12 = cons([sym("add-r-lsl"), 11, 11, 7, 3], __th_11)
    __th_13 = cons([sym("ldr-x"), 2, 11, 0], __th_12)
    __th_14 = cons([sym("str-x"), 0, 11, 0], __th_13)
    __th_15 = cons([sym("sub-r"), 0, 0, 2], __th_14)
    __th_16 = cons([sym("add-i"), 6, 0, 2047], __th_15)
    __th_17 = cons([sym("cmp-i"), 6, 4094], __th_16)
    __th_18 = cons([sym("bcond"), "hi", ".Lr5a_je_err"], __th_17)
    __th_19 = cons([sym("movz"), 1, 0, 0], __th_18)
    __th_20 = cons([sym("movz"), 2, 0, 0], __th_19)
    __th_21 = cons([sym("cbz"), 0, ".Lr5a_jt_dem"], __th_20)
    __th_22 = cons([sym("sbfm"), 6, 0, 63, 63], __th_21)
    __th_23 = cons([sym("eor-r"), 2, 0, 6], __th_22)
    __th_24 = cons([sym("sub-r"), 2, 2, 6], __th_23)
    __th_25 = cons([sym("clz"), 3, 2], __th_24)
    __th_26 = cons([sym("movz"), 11, 64, 0], __th_25)
    __th_27 = cons([sym("sub-r"), 1, 11, 3], __th_26)
    __th_28 = cons([sym("add-r"), 2, 0, 6], __th_27)
    __th_29 = cons([sym("lslv"), 2, 2, 3], __th_28)
    __th_30 = cons([sym("lsrv"), 2, 2, 3], __th_29)
    __th_31 = cons([sym("lbl"), ".Lr5a_jt_dem"], __th_30)
    __th_32 = cons([sym("movz"), 11, 0, 0], __th_31)
    __th_33 = cons([sym("cbz"), 7, ".Lr5a_jt_db0"], __th_32)
    __th_34 = cons([sym("movz"), 11, 256, 0], __th_33)
    __th_35 = cons([sym("lbl"), ".Lr5a_jt_db0"], __th_34)
    __th_36 = cons([sym("add-r"), 11, 11, 1], __th_35)
    __th_37 = cons([sym("ldr-rw"), 0, 12, 11, 1], __th_36)
    __th_38 = cons([sym("add-i"), 0, 0, 1], __th_37)
    __th_39 = cons([sym("str-rw"), 0, 12, 11, 1], __th_38)
    __th_40 = cons([sym("orr-r-lsl"), 2, 2, 1, 12], __th_39)
    __th_41 = cons([sym("orr-r-lsl"), 2, 2, 11, 16], __th_40)
    __th_42 = cons([sym("str-w"), 2, 22, 0], __th_41)
    __th_43 = cons([sym("add-i"), 22, 22, 4], __th_42)
    __th_44 = cons([sym("movz"), 10, 512, 0], __th_43)
    __th_45 = cons([sym("cbz"), 7, ".Lr5a_jt_ab0"], __th_44)
    __th_46 = cons([sym("movz"), 10, 768, 0], __th_45)
    __th_47 = cons([sym("lbl"), ".Lr5a_jt_ab0"], __th_46)
    __th_48 = cons([sym("ubfm"), 27, 27, 1, 63], __th_47)
    __th_49 = cons([sym("movz"), 13, 0, 0], __th_48)
    __th_50 = cons([sym("cbz"), 27, ".Lr5a_jt_aend"], __th_49)
    __th_51 = cons([sym("lbl"), ".Lr5a_jt_alp"], __th_50)
    __th_52 = cons([sym("rbit"), 8, 27], __th_51)
    __th_53 = cons([sym("clz"), 8, 8], __th_52)
    __th_54 = cons([sym("sub-i"), 11, 27, 1], __th_53)
    __th_55 = cons([sym("and-r"), 27, 27, 11], __th_54)
    __th_56 = cons([sym("sub-r"), 9, 8, 13], __th_55)
    __th_57 = cons([sym("add-i"), 13, 8, 1], __th_56)
    __th_58 = cons([sym("add-i"), 11, 31, 514], __th_57)
    __th_59 = cons([sym("add-r-lsl"), 11, 11, 8, 1], __th_58)
    __th_60 = cons([sym("ldr-h"), 14, 11, 0], __th_59)
    __th_61 = cons([sym("sbfm"), 14, 14, 0, 15], __th_60)
    __th_62 = cons([sym("add-i"), 6, 14, 1023], __th_61)
    __th_63 = cons([sym("cmp-i"), 6, 2046], __th_62)
    __th_64 = cons([sym("bcond"), "hi", ".Lr5a_je_err"], __th_63)
    __th_65 = cons([sym("lbl"), ".Lr5a_jt_zrl"], __th_64)
    __th_66 = cons([sym("cmp-i"), 9, 16], __th_65)
    __th_67 = cons([sym("bcond"), "lo", ".Lr5a_jt_asym"], __th_66)
    __th_68 = cons([sym("sub-i"), 9, 9, 16], __th_67)
    __th_69 = cons([sym("add-i"), 11, 10, 240], __th_68)
    __th_70 = cons([sym("ldr-rw"), 0, 12, 11, 1], __th_69)
    __th_71 = cons([sym("add-i"), 0, 0, 1], __th_70)
    __th_72 = cons([sym("str-rw"), 0, 12, 11, 1], __th_71)
    __th_73 = cons([sym("orr-r-lsl"), 2, 31, 11, 16], __th_72)
    __th_74 = cons([sym("str-w"), 2, 22, 0], __th_73)
    __th_75 = cons([sym("add-i"), 22, 22, 4], __th_74)
    __th_76 = cons([sym("b"), ".Lr5a_jt_zrl"], __th_75)
    __th_77 = cons([sym("lbl"), ".Lr5a_jt_asym"], __th_76)
    __th_78 = cons([sym("sbfm"), 6, 14, 63, 63], __th_77)
    __th_79 = cons([sym("eor-r"), 2, 14, 6], __th_78)
    __th_80 = cons([sym("sub-r"), 2, 2, 6], __th_79)
    __th_81 = cons([sym("clz"), 3, 2], __th_80)
    __th_82 = cons([sym("movz"), 11, 64, 0], __th_81)
    __th_83 = cons([sym("sub-r"), 1, 11, 3], __th_82)
    __th_84 = cons([sym("add-r"), 2, 14, 6], __th_83)
    __th_85 = cons([sym("lslv"), 2, 2, 3], __th_84)
    __th_86 = cons([sym("lsrv"), 2, 2, 3], __th_85)
    __th_87 = cons([sym("orr-r-lsl"), 11, 1, 9, 4], __th_86)
    __th_88 = cons([sym("add-r"), 11, 11, 10], __th_87)
    __th_89 = cons([sym("ldr-rw"), 0, 12, 11, 1], __th_88)
    __th_90 = cons([sym("add-i"), 0, 0, 1], __th_89)
    __th_91 = cons([sym("str-rw"), 0, 12, 11, 1], __th_90)
    __th_92 = cons([sym("orr-r-lsl"), 2, 2, 1, 12], __th_91)
    __th_93 = cons([sym("orr-r-lsl"), 2, 2, 11, 16], __th_92)
    __th_94 = cons([sym("str-w"), 2, 22, 0], __th_93)
    __th_95 = cons([sym("add-i"), 22, 22, 4], __th_94)
    __th_96 = cons([sym("cbnz"), 27, ".Lr5a_jt_alp"], __th_95)
    __th_97 = cons([sym("lbl"), ".Lr5a_jt_aend"], __th_96)
    __th_98 = cons([sym("cmp-i"), 13, 63], __th_97)
    __th_99 = cons([sym("bcond"), "ge", ".Lr5a_je_bdn"], __th_98)
    __th_100 = cons([sym("ldr-rw"), 0, 12, 10, 1], __th_99)
    __th_101 = cons([sym("add-i"), 0, 0, 1], __th_100)
    __th_102 = cons([sym("str-rw"), 0, 12, 10, 1], __th_101)
    __th_103 = cons([sym("orr-r-lsl"), 2, 31, 10, 16], __th_102)
    __th_104 = cons([sym("str-w"), 2, 22, 0], __th_103)
    return cons([sym("add-i"), 22, 22, 4], __th_104)

# Emit AArch64 NEON `flt 15 mode=0/1/4/5/11/12/13/15` fused JPEG fast & opt encoder (Gray8, Y420, RGB24->Y420, Y444).
# local
def xa_r5a_jenc_row_onto(acc):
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
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            cons([sym("lbl"), ".Lr5a_je_r16g"], __th_63)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("bcond"), "ne", ".Lr5a_je_nrgb"], __th_62))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("cmp-i"), 0, 15], __th_61))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("bcond"), "eq", ".Lr5a_je_r16g"], __th_60))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("cmp-i"), 0, 11], __th_59))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("bcond"), "eq", ".Lr5a_je_rgb8"], __th_58))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("cmp-i"), 0, 13], __th_57))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-x"), 0, 31, 1024], __th_56))
                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("bcond"), "hi", ".Lr5a_je_dn"], __th_55))
                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("cmp-r"), 22, 23], __th_54))
                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("bcond"), "hs", ".Lr5a_je_dn"], __th_53))
                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("cmp-r"), 26, 0], __th_52))
                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("ldr-x"), 0, 31, 1040], __th_51))
                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr5a_jem_lp"], __th_50))
                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("movz"), 26, 0, 0], __th_49))
                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("str-x"), 0, 31, 1088], __th_48))
                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("sub-i"), 0, 0, 2048], __th_47))
                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-w"), 0, 19, 36], __th_46))
                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("str-x"), 0, 31, 1080], __th_45))
                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("sub-i"), 0, 0, 2048], __th_44))
                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("ldr-w"), 0, 19, 32], __th_43))
                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("str-x"), 0, 31, 1072], __th_42))
                                                                                                                                                                                                                                                                                                                                            )(cons([sym("sub-i"), 0, 0, 2048], __th_41))
                                                                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-w"), 0, 19, 28], __th_40))
                                                                                                                                                                                                                                                                                                                            )(cons([sym("ldr-w"), 25, 19, 20], __th_39))
                                                                                                                                                                                                                                                                                                                    )(cons([sym("ldur-x"), 24, 19, 12], __th_38))
                                                                                                                                                                                                                                                                                                            )(cons([sym("str-x"), 0, 31, 1048], __th_37))
                                                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr5a_je_rs"], __th_36))
                                                                                                                                                                                                                                                                                            )(cons([sym("sub-i"), 23, 23, 3072], __th_35))
                                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr5a_je_nf"], __th_34))
                                                                                                                                                                                                                                                                            )(cons([sym("b"), ".Lr5a_je_rs"], __th_33))
                                                                                                                                                                                                                                                                    )(cons([sym("sub-i"), 23, 23, 1600], __th_32))
                                                                                                                                                                                                                                                            )(cons([sym("movz"), 0, 1, 0], __th_31))
                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr5a_je_io"], __th_30))
                                                                                                                                                                                                                                            )(cons([sym("bcond"), "ne", ".Lr5a_je_nf"], __th_29))
                                                                                                                                                                                                                                    )(cons([sym("cmp-i"), 5, 15], __th_28))
                                                                                                                                                                                                                            )(cons([sym("bcond"), "eq", ".Lr5a_je_io"], __th_27))
                                                                                                                                                                                                                    )(cons([sym("cmp-i"), 5, 5], __th_26))
                                                                                                                                                                                                            )(cons([sym("bcond"), "eq", ".Lr5a_je_io"], __th_25))
                                                                                                                                                                                                    )(cons([sym("cmp-i"), 5, 4], __th_24))
                                                                                                                                                                                            )(cons([sym("movz"), 0, 0, 0], __th_23))
                                                                                                                                                                                    )(cons([sym("add-r"), 23, 19, 23], __th_22))
                                                                                                                                                                            )(cons([sym("ldr-w"), 23, 19, 4], __th_21))
                                                                                                                                                                    )(cons([sym("add-r"), 22, 19, 22], __th_20))
                                                                                                                                                            )(cons([sym("ldr-w"), 22, 19, 0], __th_19))
                                                                                                                                                    )(cons([sym("str-x"), 4, 31, 1040], __th_18))
                                                                                                                                            )(cons([sym("str-x"), 0, 31, 1032], __th_17))
                                                                                                                                    )(cons([sym("ubfm"), 0, 15, 4, 27], __th_16))
                                                                                                                            )(cons([sym("str-x"), 5, 31, 1024], __th_15))
                                                                                                                    )(cons([sym("mov-rr"), 21, 3], __th_14))
                                                                                                            )(cons([sym("mov-rr"), 20, 2], __th_13))
                                                                                                    )(cons([sym("mov-rr"), 19, 1], __th_12))
                                                                                            )(cons([sym("str-x"), 27, 31, 1184], __th_11))
                                                                                    )(cons([sym("str-x"), 26, 31, 1176], __th_10))
                                                                            )(cons([sym("str-x"), 25, 31, 1168], __th_9))
                                                                    )(cons([sym("str-x"), 24, 31, 1160], __th_8))
                                                            )(cons([sym("str-x"), 23, 31, 1152], __th_7))
                                                    )(cons([sym("str-x"), 22, 31, 1144], __th_6))
                                            )(cons([sym("str-x"), 21, 31, 1136], __th_5))
                                    )(cons([sym("str-x"), 20, 31, 1128], __th_4))
                            )(cons([sym("str-x"), 19, 31, 1120], __th_3))
                    )(cons([sym("sub-i"), 31, 31, 1216], __th_2))
            )(cons([sym("lbl"), ".Lr5a_jenc_row"], __th_1))
    )(acc)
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
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_78:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_79:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_80:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_81:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_82:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_83:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_84:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_85:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_86:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_87:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_88:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_89:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (lambda __th_90: xa_r5a_jenc_ld8x8_neon(__th_90))(cons([sym("lbl"), ".Lr5a_jeb_ld"], __th_89))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("str-x"), 0, 31, 1064], __th_88))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("sub-i"), 0, 7, 3], __th_87))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("movz"), 8, 8, 0], __th_86))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr5a_jeb_r16cb"], __th_85))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("add-i"), 6, 6, 64], __th_84))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("bcond"), "eq", ".Lr5a_jeb_r16cb"], __th_83))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("cmp-i"), 7, 4], __th_82))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-i"), 6, 31, 896], __th_81))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr5a_jeb_r16c"], __th_80))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("b"), ".Lr5a_jeb_ld"], __th_79))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("str-x"), 0, 31, 1064], __th_78))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("movz"), 0, 0, 0], __th_77))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("movz"), 8, 16, 0], __th_76))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr5a_jeb_r16y"], __th_75))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("add-i"), 6, 6, 128], __th_74))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("bcond"), "lo", ".Lr5a_jeb_r16y"], __th_73))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("cmp-i"), 7, 2], __th_72))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-r-lsl"), 6, 6, 0, 3], __th_71))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("ubfm"), 0, 7, 0, 0], __th_70))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-i"), 6, 31, 640], __th_69))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("bcond"), "hs", ".Lr5a_jeb_r16c"], __th_68))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("cmp-i"), 7, 4], __th_67))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr5a_jeb_r16"], __th_66))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("b"), ".Lr5a_jeb_ld"], __th_65))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("str-x"), 7, 31, 1064], __th_64))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("movz"), 8, 8, 0], __th_63))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("add-r-lsl"), 6, 6, 7, 6], __th_62))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-i"), 6, 31, 640], __th_61))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr5a_jeb_r8"], __th_60))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("b"), ".Lr5a_jeb_ld"], __th_59))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("str-x"), 7, 31, 1064], __th_58))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr5a_jeb_s2g"], __th_57))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("add-r-lsl"), 6, 6, 8, 3], __th_56))
                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("bcond"), "eq", ".Lr5a_jeb_s2g"], __th_55))
                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("cmp-i"), 7, 1], __th_54))
                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-r-lsl"), 6, 6, 8, 3], __th_53))
                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("cbz"), 7, ".Lr5a_jeb_s2g"], __th_52))
                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-r-lsl"), 6, 20, 26, 3], __th_51))
                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-x"), 8, 31, 1032], __th_50))
                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr5a_jeb_s2"], __th_49))
                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("b"), ".Lr5a_jeb_ld"], __th_48))
                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("str-x"), 0, 31, 1064], __th_47))
                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("sub-i"), 0, 7, 3], __th_46))
                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("ubfm"), 8, 8, 1, 63], __th_45))
                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr5a_jeb_s1cb"], __th_44))
                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-r-lsl"), 6, 6, 8, 2], __th_43))
                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("bcond"), "eq", ".Lr5a_jeb_s1cb"], __th_42))
                                                                                                                                                                                                                                                                                                                                            )(cons([sym("cmp-i"), 7, 4], __th_41))
                                                                                                                                                                                                                                                                                                                                    )(cons([sym("add-r-lsl"), 6, 6, 8, 4], __th_40))
                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-r-lsl"), 6, 20, 26, 3], __th_39))
                                                                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr5a_jeb_s1c"], __th_38))
                                                                                                                                                                                                                                                                                                            )(cons([sym("b"), ".Lr5a_jeb_ld"], __th_37))
                                                                                                                                                                                                                                                                                                    )(cons([sym("str-x"), 0, 31, 1064], __th_36))
                                                                                                                                                                                                                                                                                            )(cons([sym("movz"), 0, 0, 0], __th_35))
                                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr5a_jeb_s1y"], __th_34))
                                                                                                                                                                                                                                                                            )(cons([sym("add-r-lsl"), 6, 6, 8, 3], __th_33))
                                                                                                                                                                                                                                                                    )(cons([sym("bcond"), "lo", ".Lr5a_jeb_s1y"], __th_32))
                                                                                                                                                                                                                                                            )(cons([sym("cmp-i"), 7, 2], __th_31))
                                                                                                                                                                                                                                                    )(cons([sym("add-r-lsl"), 6, 6, 0, 3], __th_30))
                                                                                                                                                                                                                                            )(cons([sym("ubfm"), 0, 7, 0, 0], __th_29))
                                                                                                                                                                                                                                    )(cons([sym("add-r-lsl"), 6, 20, 26, 4], __th_28))
                                                                                                                                                                                                                            )(cons([sym("bcond"), "hs", ".Lr5a_jeb_s1c"], __th_27))
                                                                                                                                                                                                                    )(cons([sym("cmp-i"), 7, 4], __th_26))
                                                                                                                                                                                                            )(cons([sym("ldr-x"), 8, 31, 1032], __th_25))
                                                                                                                                                                                                    )(cons([sym("bcond"), "eq", ".Lr5a_jeb_r16"], __th_24))
                                                                                                                                                                                            )(cons([sym("cmp-i"), 5, 15], __th_23))
                                                                                                                                                                                    )(cons([sym("bcond"), "eq", ".Lr5a_jeb_r16"], __th_22))
                                                                                                                                                                            )(cons([sym("cmp-i"), 5, 11], __th_21))
                                                                                                                                                                    )(cons([sym("bcond"), "eq", ".Lr5a_jeb_r8"], __th_20))
                                                                                                                                                            )(cons([sym("cmp-i"), 5, 13], __th_19))
                                                                                                                                                    )(cons([sym("bcond"), "eq", ".Lr5a_jeb_s2"], __th_18))
                                                                                                                                            )(cons([sym("cmp-i"), 5, 12], __th_17))
                                                                                                                                    )(cons([sym("lbl"), ".Lr5a_jeb_y4"], __th_16))
                                                                                                                            )(cons([sym("b"), ".Lr5a_jeb_ld"], __th_15))
                                                                                                                    )(cons([sym("str-x"), 0, 31, 1064], __th_14))
                                                                                                            )(cons([sym("movz"), 0, 0, 0], __th_13))
                                                                                                    )(cons([sym("ldr-x"), 8, 31, 1032], __th_12))
                                                                                            )(cons([sym("add-r-lsl"), 6, 20, 26, 3], __th_11))
                                                                                    )(cons([sym("lbl"), ".Lr5a_jeb_g"], __th_10))
                                                                            )(cons([sym("bcond"), "ne", ".Lr5a_jeb_y4"], __th_9))
                                                                    )(cons([sym("cmp-i"), 5, 4], __th_8))
                                                            )(cons([sym("cbz"), 5, ".Lr5a_jeb_g"], __th_7))
                                                    )(cons([sym("ldr-x"), 7, 31, 1056], __th_6))
                                            )(cons([sym("ldr-x"), 5, 31, 1024], __th_5))
                                    )(cons([sym("lbl"), ".Lr5a_jeb_lp"], __th_4))
                            )(cons([sym("str-x"), 0, 31, 1056], __th_3))
                    )(cons([sym("movz"), 0, 0, 0], __th_2))
            )(cons([sym("lbl"), ".Lr5a_je_nrgb"], __th_1))
    )(xa_r5a_jenc_rgb8(xa_r5a_jenc_rgb16(a0)))
    a2 = xa_r5a_fdct_pass_onto(a1, ".Lr5a_jfp1", 256, 0, None)
    a3 = xa_r5a_trn_quad(xa_r5a_trn_quad(xa_r5a_trn_quad(xa_r5a_trn_quad(a2, 0, 256), 16, 384), 128, 272), 144, 400)
    a4 = xa_r5a_fdct_pass_onto(a3, ".Lr5a_jfp2", 256, 0, True)
    __th_1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    cons([sym("cbnz"), 0, ".Lr5a_je_tok"], __th_2)
            )(cons([sym("ldr-x"), 0, 31, 1048], __th_1))
    )(xa_r5a_jenc_quant_neon(a4))
    __th_2 = xa_r5a_jenc_huff(__th_1)
    __th_3 = cons([sym("b"), ".Lr5a_je_bdn"], __th_2)
    __th_4 = xa_r5a_jenc_tok(__th_3)
    return xa_r5a_jenc_row_epilogue(__th_4)

# Emit AArch64 NEON 16-pixel NV12/NV21 chroma load (`ld2 {v4.8b,v5.8b}, [x3], #16`) + 2x replicate -> v4..v7 (u16), Y -> v0..v1.
# local
def xa_r5a_nv12_ld(pfx, acc):
    lsw = (pfx + "_sw")
    ldn = (pfx + "_dn")
    __th_1 = acc
    __th_2 = cons([sym("raw-u32"), 215973988], __th_1)
    __th_3 = cons([sym("tbnz"), 7, 1, lsw], __th_2)
    __th_4 = cons([sym("raw-u32"), 1308899460], __th_3)
    __th_5 = cons([sym("raw-u32"), 1308965030], __th_4)
    __th_6 = cons([sym("b"), ldn], __th_5)
    __th_7 = cons([sym("lbl"), lsw], __th_6)
    __th_8 = cons([sym("raw-u32"), 1308899462], __th_7)
    __th_9 = cons([sym("raw-u32"), 1308965028], __th_8)
    __th_10 = cons([sym("lbl"), ldn], __th_9)
    __th_11 = cons(xa_r4a_r2(1862837248, 5, 4), __th_10)
    __th_12 = cons(xa_r4a_r2(789095424, 4, 4), __th_11)
    __th_13 = cons(xa_r4a_r2(1862837248, 7, 6), __th_12)
    __th_14 = cons(xa_r4a_r2(789095424, 6, 6), __th_13)
    __th_15 = cons(xa_r4a_r2(1019282432, 0, 2), __th_14)
    __th_16 = cons(xa_r4a_r2(1862837248, 1, 0), __th_15)
    return cons(xa_r4a_r2(789095424, 0, 0), __th_16)

# Emit AArch64 NEON `flt 10 bpp=13` 16-pixel semi-planar NV12/NV21 -> RGBA32 (`ld2` + `st4.16b`, 64B/iter).
# Entry: x1=dp, x2=yp, x3=uvp, x4=w, x15=subm (0=NV12 studio, 1=NV12 full, 2=NV21 studio, 3=NV21 full).
# local
def xa_r5a_nv12_onto(acc):
    __th_1 = acc
    __th_2 = cons([sym("lbl"), ".Lr5a_nv12"], __th_1)
    __th_3 = cons([sym("ubfm"), 6, 4, 4, 63], __th_2)
    __th_4 = cons([sym("ubfm"), 6, 6, 60, 59], __th_3)
    __th_5 = cons([sym("cbz"), 6, ".Lr5a_col_z"], __th_4)
    __th_6 = cons([sym("ubfm"), 7, 15, 0, 3], __th_5)
    __th_7 = cons([sym("mov-rr"), 12, 6], __th_6)
    __th_8 = cons([sym("raw-u32"), 1325918195], __th_7)
    __th_9 = cons([sym("tbnz"), 7, 0, ".Lr5a_nvf"], __th_8)
    __th_10 = xa_r5a_dup_s4_full(20, 19077, __th_9)
    __th_11 = xa_r5a_dup_s4_full(21, 26149, __th_10)
    __th_12 = xa_r5a_dup_s4_full(22, 6419, __th_11)
    __th_13 = xa_r5a_dup_s4_full(23, 13320, __th_12)
    __th_14 = xa_r5a_dup_s4_full(24, 33050, __th_13)
    __th_15 = xa_r5a_dup_s4_full(25, -14234, __th_14)
    __th_16 = xa_r5a_dup_s4_full(26, 8708, __th_15)
    __th_17 = cons([sym("lbl"), ".Lr5a_nvs_lp"], __th_16)
    __th_18 = xa_r5a_nv12_ld(".Lr5a_nvs", __th_17)
    __th_19 = xa_r5a_dup_s4_full(18, -17685, __th_18)
    __th_20 = xa_r5a_vp8_yuv8(0, 4, 6, __th_19)
    __th_21 = cons([sym("v-mov"), 0, 28], __th_20)
    __th_22 = cons([sym("v-mov"), 4, 29], __th_21)
    __th_23 = cons([sym("v-mov"), 6, 30], __th_22)
    __th_24 = xa_r5a_vp8_yuv8(1, 5, 7, __th_23)
    __th_25 = cons(xa_r4a_r2(773924864, 16, 0), __th_24)
    __th_26 = cons(xa_r4a_r2(773924864, 17, 4), __th_25)
    __th_27 = cons(xa_r4a_r2(773924864, 18, 6), __th_26)
    __th_28 = cons(xa_r4a_r2(1847666688, 16, 28), __th_27)
    __th_29 = cons(xa_r4a_r2(1847666688, 17, 29), __th_28)
    __th_30 = cons(xa_r4a_r2(1847666688, 18, 30), __th_29)
    __th_31 = cons([sym("raw-u32"), 1285488688], __th_30)
    __th_32 = cons([sym("sub-i"), 12, 12, 16], __th_31)
    __th_33 = cons([sym("cbnz"), 12, ".Lr5a_nvs_lp"], __th_32)
    __th_34 = cons([sym("mov-rr"), 0, 6], __th_33)
    __th_35 = cons([sym("b"), ".Lr5a_col_r"], __th_34)
    __th_36 = cons([sym("lbl"), ".Lr5a_nvf"], __th_35)
    __th_37 = xa_r5a_dup_s4_full(20, 91881, __th_36)
    __th_38 = xa_r5a_dup_s4_full(21, -22554, __th_37)
    __th_39 = xa_r5a_dup_s4_full(22, -46802, __th_38)
    __th_40 = xa_r5a_dup_s4_full(23, 116130, __th_39)
    __th_41 = xa_r5a_dup_s4_full(24, 32768, __th_40)
    __th_42 = cons([sym("movz"), 14, 128, 0], __th_41)
    __th_43 = cons(xa_r4a_r2(1308756992, 26, 14), __th_42)
    __th_44 = cons([sym("lbl"), ".Lr5a_nvf_lp"], __th_43)
    __th_45 = xa_r5a_nv12_ld(".Lr5a_nvf", __th_44)
    __th_46 = cons([sym("v-sub"), sym("h8"), 4, 4, 26], __th_45)
    __th_47 = cons([sym("v-sub"), sym("h8"), 5, 5, 26], __th_46)
    __th_48 = cons([sym("v-sub"), sym("h8"), 6, 6, 26], __th_47)
    __th_49 = cons([sym("v-sub"), sym("h8"), 7, 7, 26], __th_48)
    __th_50 = xa_r5a_jpeg_ycc8(0, 4, 6, __th_49)
    __th_51 = cons(xa_r4a_r2(773924864, 16, 28), __th_50)
    __th_52 = cons(xa_r4a_r2(773924864, 17, 29), __th_51)
    __th_53 = cons(xa_r4a_r2(773924864, 18, 30), __th_52)
    __th_54 = xa_r5a_jpeg_ycc8(1, 5, 7, __th_53)
    __th_55 = cons(xa_r4a_r2(1847666688, 16, 28), __th_54)
    __th_56 = cons(xa_r4a_r2(1847666688, 17, 29), __th_55)
    __th_57 = cons(xa_r4a_r2(1847666688, 18, 30), __th_56)
    __th_58 = cons([sym("raw-u32"), 1285488688], __th_57)
    __th_59 = cons([sym("sub-i"), 12, 12, 16], __th_58)
    __th_60 = cons([sym("cbnz"), 12, ".Lr5a_nvf_lp"], __th_59)
    __th_61 = cons([sym("mov-rr"), 0, 6], __th_60)
    return cons([sym("b"), ".Lr5a_col_r"], __th_61)

# Top-level AArch64 NEON color leaf (`rt_r5_color_hw`: flt 9/10/11 row & strip color kernels).
# local
def xa_r5a_color_ir(lbl):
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
                                                                                                (lambda __th_12: cons([sym("ret")], __th_12))(cons([sym("str-x"), 31, 28, 224], __th_11))
                                                                                        )(cons([sym("lbl"), ".Lr5a_col_r"], __th_10))
                                                                                )(cons([sym("movz"), 0, 0, 0], __th_9))
                                                                        )(cons([sym("lbl"), ".Lr5a_col_z"], __th_8))
                                                                )(xa_r5a_nv12_onto(__th_7))
                                                        )(xa_r5a_color_onto(__th_6))
                                                )(xa_r5a_color_rgb420_onto(__th_5))
                                        )(xa_r5a_color_row_onto(__th_4))
                                )(cons([sym("ubfm"), 0, 0, 0, 3], __th_3))
                        )(cons([sym("ubfm"), 5, 0, 4, 7], __th_2))
                )(cons([sym("ubfm"), 15, 0, 12, 63], __th_1))
        )([[sym("lbl"), lbl]])
    )

# Emit AArch64 NEON `flt 19 mode=2` (bpp=8 on rt_r5_jdec_hw) 8x8 Progressive Strip IDCT reusing Wave M1A NEON IDCT!
# local
def xa_r5a_jprog_idct_onto(acc):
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
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_78:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_79:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_80:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_81:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_82:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_83:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_84:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_85:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_86:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_87:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            cons([sym("bcond"), "lo", ".Lr5a_jpi_sc"], __th_87)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("cmp-i"), 7, 64], __th_86))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-i"), 7, 7, 1], __th_85))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("str-w"), 0, 12, 0], __th_84))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-r-lsl"), 12, 12, 2, 2], __th_83))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("add-i"), 12, 31, 0], __th_82))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("ldr-b"), 2, 11, 0], __th_81))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("add-r"), 11, 8, 7], __th_80))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("mul"), 0, 0, 1], __th_79))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("sbfm"), 1, 1, 0, 15], __th_78))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("ldr-h"), 1, 10, 0], __th_77))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("add-r-lsl"), 10, 21, 7, 1], __th_76))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("sbfm"), 0, 0, 0, 15], __th_75))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-h"), 0, 9, 0], __th_74))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-r-lsl"), 9, 6, 7, 1], __th_73))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr5a_jpi_sc"], __th_72))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-i"), 8, 21, 128], __th_71))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("movz"), 7, 0, 0], __th_70))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr5a_jpi_fl"], __th_69))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("b"), ".Lr5a_jpi_bxn"], __th_68))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("cbnz"), 2, ".Lr5a_jpi_dcl"], __th_67))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("sub-i"), 2, 2, 1], __th_66))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-r"), 1, 1, 24], __th_65))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("str-d"), 0, 1, 0], __th_64))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr5a_jpi_dcl"], __th_63))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("movz"), 2, 8, 0], __th_62))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("mov-rr"), 1, 27], __th_61))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons(xa_r4a_r2(1308691456, 0, 0), __th_60))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr5a_jpi_dc2"], __th_59))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("movz"), 0, 255, 0], __th_58))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("bcond"), "le", ".Lr5a_jpi_dc2"], __th_57))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("cmp-i"), 0, 255], __th_56))
                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr5a_jpi_dc1"], __th_55))
                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("movz"), 0, 0, 0], __th_54))
                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("bcond"), "ge", ".Lr5a_jpi_dc1"], __th_53))
                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("cmp-i"), 0, 0], __th_52))
                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-i"), 0, 0, 128], __th_51))
                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("sbfm"), 0, 0, 3, 63], __th_50))
                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-i"), 0, 0, 4], __th_49))
                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("mul"), 0, 0, 1], __th_48))
                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("sbfm"), 1, 1, 0, 15], __th_47))
                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-h"), 1, 21, 0], __th_46))
                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("sbfm"), 0, 0, 0, 15], __th_45))
                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-h"), 0, 6, 0], __th_44))
                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("cbnz"), 0, ".Lr5a_jpi_fl"], __th_43))
                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("bcond"), "lo", ".Lr5a_jpi_dck"], __th_42))
                                                                                                                                                                                                                                                                                                                                            )(cons([sym("cmp-i"), 7, 128], __th_41))
                                                                                                                                                                                                                                                                                                                                    )(cons([sym("add-i"), 7, 7, 8], __th_40))
                                                                                                                                                                                                                                                                                                                            )(cons([sym("orr-r"), 0, 0, 1], __th_39))
                                                                                                                                                                                                                                                                                                                    )(cons([sym("ldr-x"), 1, 1, 0], __th_38))
                                                                                                                                                                                                                                                                                                            )(cons([sym("add-r"), 1, 6, 7], __th_37))
                                                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr5a_jpi_dck"], __th_36))
                                                                                                                                                                                                                                                                                            )(cons([sym("movz"), 7, 8, 0], __th_35))
                                                                                                                                                                                                                                                                                    )(cons([sym("ubfm"), 0, 0, 16, 63], __th_34))
                                                                                                                                                                                                                                                                            )(cons([sym("ldr-x"), 0, 6, 0], __th_33))
                                                                                                                                                                                                                                                                    )(cons([sym("add-r"), 27, 27, 19], __th_32))
                                                                                                                                                                                                                                                            )(cons([sym("add-r-lsl"), 27, 27, 26, 3], __th_31))
                                                                                                                                                                                                                                                    )(cons([sym("mul"), 27, 0, 24], __th_30))
                                                                                                                                                                                                                                            )(cons([sym("ubfm"), 0, 25, 61, 60], __th_29))
                                                                                                                                                                                                                                    )(cons([sym("add-r-lsl"), 6, 20, 6, 7], __th_28))
                                                                                                                                                                                                                            )(cons([sym("add-r"), 6, 6, 26], __th_27))
                                                                                                                                                                                                                    )(cons([sym("mul"), 6, 25, 22], __th_26))
                                                                                                                                                                                                            )(cons([sym("bcond"), "hs", ".Lr5a_jpi_byn"], __th_25))
                                                                                                                                                                                                    )(cons([sym("cmp-r"), 26, 22], __th_24))
                                                                                                                                                                                            )(cons([sym("lbl"), ".Lr5a_jpi_bx"], __th_23))
                                                                                                                                                                                    )(cons([sym("movz"), 26, 0, 0], __th_22))
                                                                                                                                                                            )(cons([sym("bcond"), "hs", ".Lr5a_jpi_dn"], __th_21))
                                                                                                                                                                    )(cons([sym("cmp-r"), 25, 23], __th_20))
                                                                                                                                                            )(cons([sym("lbl"), ".Lr5a_jpi_by"], __th_19))
                                                                                                                                                    )(cons([sym("movz"), 25, 0, 0], __th_18))
                                                                                                                                            )(cons([sym("ubfm"), 24, 15, 61, 60], __th_17))
                                                                                                                                    )(cons([sym("mov-rr"), 23, 4], __th_16))
                                                                                                                            )(cons([sym("mov-rr"), 22, 15], __th_15))
                                                                                                                    )(cons([sym("mov-rr"), 21, 3], __th_14))
                                                                                                            )(cons([sym("mov-rr"), 20, 2], __th_13))
                                                                                                    )(cons([sym("mov-rr"), 19, 1], __th_12))
                                                                                            )(cons([sym("str-x"), 27, 31, 576], __th_11))
                                                                                    )(cons([sym("str-x"), 26, 31, 568], __th_10))
                                                                            )(cons([sym("str-x"), 25, 31, 560], __th_9))
                                                                    )(cons([sym("str-x"), 24, 31, 552], __th_8))
                                                            )(cons([sym("str-x"), 23, 31, 544], __th_7))
                                                    )(cons([sym("str-x"), 22, 31, 536], __th_6))
                                            )(cons([sym("str-x"), 21, 31, 528], __th_5))
                                    )(cons([sym("str-x"), 20, 31, 520], __th_4))
                            )(cons([sym("str-x"), 19, 31, 512], __th_3))
                    )(cons([sym("sub-i"), 31, 31, 640], __th_2))
            )(cons([sym("lbl"), ".Lr5a_jprog_idct"], __th_1))
    )(acc)
    a1 = xa_r5a_idct_pass_onto(a0, ".Lr5a_jpip1", 0, 0, 1024, 11)
    a2 = xa_r5a_trn_quad(xa_r5a_trn_quad(xa_r5a_trn_quad(xa_r5a_trn_quad(a1, 0, 256), 16, 384), 128, 272), 144, 400)
    a3 = xa_r5a_idct_pass_onto(a2, ".Lr5a_jpip2", 256, 0, 131072, 18)
    __th_1 = xa_r5a_idct_st8_half(xa_r5a_idct_st8_half((
        lambda __th_1:
            (
                lambda __th_2:
                    (lambda __th_3: cons([sym("mov-rr"), 1, 24], __th_3))(cons([sym("mov-rr"), 0, 27], __th_2))
            )(xa_r5a_dup_s4(27, 128, __th_1))
    )(a3), 0), 16)
    __th_2 = cons([sym("lbl"), ".Lr5a_jpi_bxn"], __th_1)
    __th_3 = cons([sym("add-i"), 26, 26, 1], __th_2)
    __th_4 = cons([sym("b"), ".Lr5a_jpi_bx"], __th_3)
    __th_5 = cons([sym("lbl"), ".Lr5a_jpi_byn"], __th_4)
    __th_6 = cons([sym("add-i"), 25, 25, 1], __th_5)
    __th_7 = cons([sym("b"), ".Lr5a_jpi_by"], __th_6)
    __th_8 = cons([sym("lbl"), ".Lr5a_jpi_dn"], __th_7)
    __th_9 = cons([sym("ldr-x"), 19, 31, 512], __th_8)
    __th_10 = cons([sym("ldr-x"), 20, 31, 520], __th_9)
    __th_11 = cons([sym("ldr-x"), 21, 31, 528], __th_10)
    __th_12 = cons([sym("ldr-x"), 22, 31, 536], __th_11)
    __th_13 = cons([sym("ldr-x"), 23, 31, 544], __th_12)
    __th_14 = cons([sym("ldr-x"), 24, 31, 552], __th_13)
    __th_15 = cons([sym("ldr-x"), 25, 31, 560], __th_14)
    __th_16 = cons([sym("ldr-x"), 26, 31, 568], __th_15)
    __th_17 = cons([sym("ldr-x"), 27, 31, 576], __th_16)
    __th_18 = cons([sym("add-i"), 31, 31, 640], __th_17)
    __th_19 = cons([sym("movz"), 0, 1, 0], __th_18)
    return cons([sym("b"), ".Lr5a_jd_r"], __th_19)

# Top-level AArch64 NEON fused JPEG decoder leaf (`rt_r5_jdec_hw`: flt 16 modes 0..9 & flt 19 bpp=8 8x8 prog IDCT).
# local
def xa_r5a_jdec_ir(lbl):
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
                                                                                                                (lambda __th_14: cons([sym("ret")], __th_14))(cons([sym("str-x"), 31, 28, 224], __th_13))
                                                                                                        )(cons([sym("lbl"), ".Lr5a_jd_r"], __th_12))
                                                                                                )(cons([sym("movz"), 0, 0, 0], __th_11))
                                                                                        )(cons([sym("lbl"), ".Lr5a_jd_z"], __th_10))
                                                                                )(xa_r5a_jprog_idct_onto(__th_9))
                                                                        )(xa_r5a_jdec_row_onto(__th_8))
                                                                )(cons([sym("bcond"), "ne", ".Lr5a_jd_z"], __th_7))
                                                        )(cons([sym("cmp-i"), 5, 2], __th_6))
                                                )(cons([sym("bcond"), "eq", ".Lr5a_jprog_idct"], __th_5))
                                        )(cons([sym("cmp-i"), 5, 8], __th_4))
                                )(cons([sym("ubfm"), 0, 0, 0, 3], __th_3))
                        )(cons([sym("ubfm"), 5, 0, 4, 7], __th_2))
                )(cons([sym("ubfm"), 15, 0, 12, 63], __th_1))
        )([[sym("lbl"), lbl]])
    )

# Emit AArch64 pure-GPR SWAR `flt 14` JPEG token bitstream emitter (x1=dp, x2=toks, x3=htab, x4=cnt).
# local
def xa_r5a_jenc_emit_onto(acc):
    __th_1 = acc
    __th_2 = cons([sym("lbl"), ".Lr5a_jtok_emit"], __th_1)
    __th_3 = cons([sym("cbnz"), 5, ".Lr5a_je_z"], __th_2)
    __th_4 = cons([sym("ldr-w"), 5, 1, 0], __th_3)
    __th_5 = cons([sym("add-r"), 5, 1, 5], __th_4)
    __th_6 = cons([sym("ldr-w"), 8, 1, 4], __th_5)
    __th_7 = cons([sym("sub-i"), 8, 8, 16], __th_6)
    __th_8 = cons([sym("add-r"), 8, 1, 8], __th_7)
    __th_9 = cons([sym("ldur-x"), 12, 1, 12], __th_8)
    __th_10 = cons([sym("ldr-w"), 13, 1, 20], __th_9)
    __th_11 = cons([sym("movz"), 9, 0, 0], __th_10)
    __th_12 = cons([sym("movz"), 14, 257, 0], __th_11)
    __th_13 = cons([sym("movk"), 14, 257, 1], __th_12)
    __th_14 = cons([sym("movz"), 15, 32896, 0], __th_13)
    __th_15 = cons([sym("movk"), 15, 32896, 1], __th_14)
    __th_16 = cons([sym("lbl"), ".Lr5a_je14_lp"], __th_15)
    __th_17 = cons([sym("cmp-r"), 9, 4], __th_16)
    __th_18 = cons([sym("bcond"), "hs", ".Lr5a_je14_dr"], __th_17)
    __th_19 = cons([sym("cmp-r"), 5, 8], __th_18)
    __th_20 = cons([sym("bcond"), "hi", ".Lr5a_je14_dr"], __th_19)
    __th_21 = cons([sym("ldr-rw"), 7, 2, 9, 1], __th_20)
    __th_22 = cons([sym("ubfm"), 6, 7, 26, 31], __th_21)
    __th_23 = cons([sym("cbnz"), 6, ".Lr5a_je14_dr"], __th_22)
    __th_24 = cons([sym("ubfm"), 11, 7, 16, 25], __th_23)
    __th_25 = cons([sym("ldr-rw"), 0, 3, 11, 1], __th_24)
    __th_26 = cons([sym("ubfm"), 6, 0, 16, 31], __th_25)
    __th_27 = cons([sym("ubfm"), 0, 0, 0, 15], __th_26)
    __th_28 = cons([sym("ubfm"), 11, 7, 12, 15], __th_27)
    __th_29 = cons([sym("add-r"), 10, 6, 11], __th_28)
    __th_30 = cons([sym("cmp-i"), 10, 32], __th_29)
    __th_31 = cons([sym("bcond"), "hi", ".Lr5a_je14_dr"], __th_30)
    __th_32 = cons([sym("lslv"), 0, 0, 11], __th_31)
    __th_33 = cons([sym("ubfm"), 7, 7, 0, 11], __th_32)
    __th_34 = cons([sym("orr-r"), 0, 0, 7], __th_33)
    __th_35 = cons([sym("lslv"), 12, 12, 10], __th_34)
    __th_36 = cons([sym("orr-r"), 12, 12, 0], __th_35)
    __th_37 = cons([sym("add-r"), 13, 13, 10], __th_36)
    __th_38 = cons([sym("cmp-i"), 13, 32], __th_37)
    __th_39 = cons([sym("bcond"), "lo", ".Lr5a_je14_nx"], __th_38)
    __th_40 = cons([sym("sub-i"), 13, 13, 32], __th_39)
    __th_41 = cons([sym("lsrv"), 0, 12, 13], __th_40)
    __th_42 = cons([sym("ubfm"), 0, 0, 0, 31], __th_41)
    __th_43 = cons([sym("mvn-r"), 6, 0], __th_42)
    __th_44 = cons([sym("sub-r"), 6, 6, 14], __th_43)
    __th_45 = cons([sym("and-r"), 6, 6, 0], __th_44)
    __th_46 = cons([sym("and-r"), 6, 6, 15], __th_45)
    __th_47 = cons([sym("cbnz"), 6, ".Lr5a_je14_ff"], __th_46)
    __th_48 = cons([sym("rev32"), 0, 0], __th_47)
    __th_49 = cons([sym("str-w"), 0, 5, 0], __th_48)
    __th_50 = cons([sym("add-i"), 5, 5, 4], __th_49)
    __th_51 = cons([sym("b"), ".Lr5a_je14_nx"], __th_50)
    __th_52 = cons([sym("lbl"), ".Lr5a_je14_ff"], __th_51)
    __th_53 = cons([sym("rev32"), 0, 0], __th_52)
    __th_54 = cons([sym("movz"), 6, 4, 0], __th_53)
    __th_55 = cons([sym("lbl"), ".Lr5a_je14_fl"], __th_54)
    __th_56 = cons([sym("ubfm"), 7, 0, 0, 7], __th_55)
    __th_57 = cons([sym("str-b"), 7, 5, 0], __th_56)
    __th_58 = cons([sym("add-i"), 5, 5, 1], __th_57)
    __th_59 = cons([sym("cmp-i"), 7, 255], __th_58)
    __th_60 = cons([sym("bcond"), "ne", ".Lr5a_je14_fn"], __th_59)
    __th_61 = cons([sym("str-b"), 31, 5, 0], __th_60)
    __th_62 = cons([sym("add-i"), 5, 5, 1], __th_61)
    __th_63 = cons([sym("lbl"), ".Lr5a_je14_fn"], __th_62)
    __th_64 = cons([sym("ubfm"), 0, 0, 8, 63], __th_63)
    __th_65 = cons([sym("sub-i"), 6, 6, 1], __th_64)
    __th_66 = cons([sym("cbnz"), 6, ".Lr5a_je14_fl"], __th_65)
    __th_67 = cons([sym("lbl"), ".Lr5a_je14_nx"], __th_66)
    __th_68 = cons([sym("add-i"), 9, 9, 1], __th_67)
    __th_69 = cons([sym("b"), ".Lr5a_je14_lp"], __th_68)
    __th_70 = cons([sym("lbl"), ".Lr5a_je14_dr"], __th_69)
    __th_71 = cons([sym("cmp-i"), 13, 8], __th_70)
    __th_72 = cons([sym("bcond"), "lo", ".Lr5a_je14_ms"], __th_71)
    __th_73 = cons([sym("sub-i"), 13, 13, 8], __th_72)
    __th_74 = cons([sym("lsrv"), 6, 12, 13], __th_73)
    __th_75 = cons([sym("ubfm"), 6, 6, 0, 7], __th_74)
    __th_76 = cons([sym("str-b"), 6, 5, 0], __th_75)
    __th_77 = cons([sym("add-i"), 5, 5, 1], __th_76)
    __th_78 = cons([sym("cmp-i"), 6, 255], __th_77)
    __th_79 = cons([sym("bcond"), "ne", ".Lr5a_je14_dr"], __th_78)
    __th_80 = cons([sym("str-b"), 31, 5, 0], __th_79)
    __th_81 = cons([sym("add-i"), 5, 5, 1], __th_80)
    __th_82 = cons([sym("b"), ".Lr5a_je14_dr"], __th_81)
    __th_83 = cons([sym("lbl"), ".Lr5a_je14_ms"], __th_82)
    __th_84 = cons([sym("movz"), 6, 1, 0], __th_83)
    __th_85 = cons([sym("lslv"), 6, 6, 13], __th_84)
    __th_86 = cons([sym("sub-i"), 6, 6, 1], __th_85)
    __th_87 = cons([sym("and-r"), 12, 12, 6], __th_86)
    __th_88 = cons([sym("sub-r"), 5, 5, 1], __th_87)
    __th_89 = cons([sym("str-w"), 5, 1, 0], __th_88)
    __th_90 = cons([sym("stur-x"), 12, 1, 12], __th_89)
    __th_91 = cons([sym("str-w"), 13, 1, 20], __th_90)
    __th_92 = cons([sym("str-w"), 9, 1, 56], __th_91)
    __th_93 = cons([sym("movz"), 0, 1, 0], __th_92)
    return cons([sym("b"), ".Lr5a_je_r"], __th_93)

# Top-level AArch64 NEON fused JPEG encoder leaf (`rt_r5_jenc_hw`: flt 14 SWAR emit & flt 15 modes 0/1/4/5/11/12/13/15).
# local
def xa_r5a_jenc_ir(lbl):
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
                                                                                                                                                                                                                                            (lambda __th_30: cons([sym("ret")], __th_30))(cons([sym("str-x"), 31, 28, 224], __th_29))
                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr5a_je_r"], __th_28))
                                                                                                                                                                                                                            )(cons([sym("movz"), 0, 0, 0], __th_27))
                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lr5a_je_z"], __th_26))
                                                                                                                                                                                                            )(xa_r5a_jenc_emit_onto(__th_25))
                                                                                                                                                                                                    )(xa_r5a_jenc_row_onto(__th_24))
                                                                                                                                                                                            )(cons([sym("bcond"), "ne", ".Lr5a_je_z"], __th_23))
                                                                                                                                                                                    )(cons([sym("cmp-i"), 5, 15], __th_22))
                                                                                                                                                                            )(cons([sym("bcond"), "eq", ".Lr5a_jenc_row"], __th_21))
                                                                                                                                                                    )(cons([sym("cmp-i"), 5, 13], __th_20))
                                                                                                                                                            )(cons([sym("bcond"), "eq", ".Lr5a_jenc_row"], __th_19))
                                                                                                                                                    )(cons([sym("cmp-i"), 5, 12], __th_18))
                                                                                                                                            )(cons([sym("bcond"), "eq", ".Lr5a_jenc_row"], __th_17))
                                                                                                                                    )(cons([sym("cmp-i"), 5, 11], __th_16))
                                                                                                                            )(cons([sym("bcond"), "eq", ".Lr5a_jenc_row"], __th_15))
                                                                                                                    )(cons([sym("cmp-i"), 5, 5], __th_14))
                                                                                                            )(cons([sym("bcond"), "eq", ".Lr5a_jenc_row"], __th_13))
                                                                                                    )(cons([sym("cmp-i"), 5, 4], __th_12))
                                                                                            )(cons([sym("bcond"), "eq", ".Lr5a_jenc_row"], __th_11))
                                                                                    )(cons([sym("cmp-i"), 5, 1], __th_10))
                                                                            )(cons([sym("bcond"), "eq", ".Lr5a_jenc_row"], __th_9))
                                                                    )(cons([sym("cmp-i"), 5, 0], __th_8))
                                                            )(cons([sym("bcond"), "ne", ".Lr5a_je_z"], __th_7))
                                                    )(cons([sym("cmp-i"), 0, 15], __th_6))
                                            )(cons([sym("bcond"), "eq", ".Lr5a_jtok_emit"], __th_5))
                                    )(cons([sym("cmp-i"), 0, 14], __th_4))
                            )(cons([sym("ubfm"), 0, 0, 0, 3], __th_3))
                    )(cons([sym("ubfm"), 5, 0, 4, 7], __th_2))
            )(cons([sym("ubfm"), 15, 0, 12, 63], __th_1))
    )([[sym("lbl"), lbl]]))

# Dispatch R5 hand-assembled AArch64 NEON `a64-media-hw` routines by name (returns nil if not an R5 leaf).
def xa_a64_r5_media_leaf_ir(fname, lbl):
    if al_equal(fname, "rt_r5_png_unfilter_hw"):
        return xa_r5a_png_unfilter_ir(lbl)
    elif al_equal(fname, "rt_r5_media_ext_hw"):
        return xa_r5a_media_ext_ir(lbl)
    elif al_equal(fname, "rt_r5_inflate_hw"):
        return xa_r5a_inflate_ir(lbl)
    elif al_equal(fname, "rt_r5_color_hw"):
        return xa_r5a_color_ir(lbl)
    elif al_equal(fname, "rt_r5_jdec_hw"):
        return xa_r5a_jdec_ir(lbl)
    elif al_equal(fname, "rt_r5_jenc_hw"):
        return xa_r5a_jenc_ir(lbl)
    elif al_equal(fname, "rt_r5_vp8l_xform_hw"):
        return xa_r5a_vp8l_xform_ir(lbl)
    elif al_equal(fname, "rt_r5_idct8x8_hw"):
        return xa_r5a_idct8x8_ir(lbl)
    elif al_equal(fname, "rt_r5_fdct8x8_hw"):
        return xa_r5a_fdct8x8_ir(lbl)
    elif al_equal(fname, "rt_r5_vp8_lpf_hw"):
        return xa_r5a_vp8_lpf_ir(lbl)
    else:
        return None

# AArch64 VP8L pixel-stream decoder (`xa-r5a-vp8l-port-body`, inlined into `rt_w1r5_vp8l_dec_ext`).
# Reloads >= 57 valid LSB-first bits of the VP8L stream at bit position q into bw.
# local
def xa_r5a_vp8l_reload():
    return [
        sym("set!"),
        sym("bw"),
        [
            sym("shr"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rp")], [sym("shr"), sym("q"), 3]],
            [sym("and"), sym("q"), 7]
        ]
    ]

# Looks up the 10-bit primary entry at table offset off into e, resolving a len==15 secondary link; e=0 on miss.
# local
def xa_r5a_vp8l_look(off, is_b):
    return [sym("progn"), [sym("set!"), sym("e"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("vt")], [sym("+"), off, [sym("shl"), [sym("and"), sym("bw"), 1023], 2]]]]], [sym("if"), [sym("=="), [sym("and"), ([sym("shr"), sym("e"), 8] if al_truthy(is_b) else sym("e")), 15], 15], [sym("let*"), [[sym("sb"), sym("i64"), ([sym("and"), sym("e"), 7] if al_truthy(is_b) else [sym("and"), [sym("shr"), sym("e"), 4], 7])], [sym("ix"), sym("i64"), [sym("+"), [sym("and"), [sym("shr"), sym("e"), (12 if al_truthy(is_b) else 8)], 65535], [sym("and"), [sym("shr"), sym("bw"), 10], [sym("-"), [sym("shl"), 1, sym("sb")], 1]]]]], [sym("if"), [sym("or"), [sym("<"), sym("sb"), 1], [sym(">"), sym("sb"), 5], [sym("u>="), sym("ix"), sym("sec_len")]], [sym("set!"), sym("e"), 0], [sym("set!"), sym("e"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("secp")], [sym("shl"), sym("ix"), 2]]]]]]]]

# Consumes the low `ln` bits of bw (advancing q by ln).
# local
def xa_r5a_vp8l_eat(ln):
    return [sym("let"), [[sym("k"), sym("i64"), ln]], [sym("set!"), sym("q"), [sym("+"), sym("q"), sym("k")]], [sym("set!"), sym("bw"), [sym("shr"), sym("bw"), sym("k")]]]

# Reads RFC 9649 prefix symbol `code` (0..39) extra bits into v (unsigned < 4 guard; reloads bw at q first when rl).
# local
def xa_r5a_vp8l_prefix(code, v, rl):
    return [sym("if"), [sym("u<"), code, 4], [sym("set!"), v, [sym("+"), code, 1]], [sym("let"), [[sym("eb"), sym("i64"), [sym("shr"), [sym("-"), code, 2], 1]]], (xa_r5a_vp8l_reload() if al_truthy(rl) else [sym("progn")]), [sym("set!"), v, [sym("+"), [sym("+"), [sym("shl"), [sym("+"), 2, [sym("and"), code, 1]], sym("eb")], [sym("and"), sym("bw"), [sym("-"), [sym("shl"), 1, sym("eb")], 1]]], 1]], xa_r5a_vp8l_eat(sym("eb"))]]

# Stores literal ARGB px at pixel i, updates the color cache, and commits p=q, i+=1.
# local
def xa_r5a_vp8l_emit():
    return [
        sym("progn"),
        [
            sym("store"),
            sym("i32"),
            [sym("i64->ptr"), sym("dp")],
            [sym("shl"), sym("i"), 2],
            [sym("trunc"), sym("i32"), sym("px")]
        ],
        [
            sym("if"),
            [sym(">"), sym("cb"), 0],
            [
                sym("store"),
                sym("i32"),
                [sym("i64->ptr"), sym("ccp")],
                [
                    sym("shl"),
                    [sym("shr"), [sym("and"), [sym("*"), sym("px"), 506832829], 4294967295], sym("ccsh")],
                    2
                ],
                [sym("trunc"), sym("i32"), sym("px")]
            ]
        ],
        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
        [sym("set!"), sym("p"), sym("q")]
    ]

# Copies ml pixels from distance dist (with color-cache inserts), or sets status -10 on invalid back-reference.
# local
def xa_r5a_vp8l_lz77():
    return [
        sym("if"),
        [
            sym("or"),
            [sym("u>"), sym("dist"), sym("i")],
            [sym("u>"), sym("ml"), [sym("-"), sym("n"), sym("i")]]
        ],
        [sym("set!"), sym("st"), -10],
        [
            sym("let"),
            [[sym("k"), sym("i64"), 0]],
            [
                sym("while"),
                [sym("<"), sym("k"), sym("ml")],
                [
                    sym("set!"),
                    sym("px"),
                    [
                        sym("zext"),
                        sym("i64"),
                        [
                            sym("load"),
                            sym("i32"),
                            [sym("i64->ptr"), sym("dp")],
                            [sym("shl"), [sym("-"), [sym("+"), sym("i"), sym("k")], sym("dist")], 2]
                        ]
                    ]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    [sym("i64->ptr"), sym("dp")],
                    [sym("shl"), [sym("+"), sym("i"), sym("k")], 2],
                    [sym("trunc"), sym("i32"), sym("px")]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("cb"), 0],
                    [
                        sym("store"),
                        sym("i32"),
                        [sym("i64->ptr"), sym("ccp")],
                        [
                            sym("shl"),
                            [sym("shr"), [sym("and"), [sym("*"), sym("px"), 506832829], 4294967295], sym("ccsh")],
                            2
                        ],
                        [sym("trunc"), sym("i32"), sym("px")]
                    ]
                ],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("ml")]],
            [sym("set!"), sym("p"), sym("q")]
        ]
    ]

# Handles G symbol sym >= 256 (bw past G code): color-cache hit (sym >= 280) or LZ77 back-reference.
# local
def xa_r5a_vp8l_copy():
    return [sym("if"), [sym("u>="), sym("sym"), 280], [sym("if"), [sym("u>="), [sym("-"), sym("sym"), 280], sym("cc_sz")], [sym("set!"), sym("st"), 2], [sym("progn"), [sym("set!"), sym("px"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("ccp")], [sym("shl"), [sym("-"), sym("sym"), 280], 2]]]], xa_r5a_vp8l_emit()]], [sym("let"), [[sym("lc"), sym("i64"), [sym("-"), sym("sym"), 256]], [sym("ml"), sym("i64"), 0], [sym("dc"), sym("i64"), 0], [sym("dv"), sym("i64"), 0], [sym("dist"), sym("i64"), 0]], xa_r5a_vp8l_prefix(sym("lc"), sym("ml"), None), xa_r5a_vp8l_look(16384, None), [sym("if"), [sym("=="), sym("e"), 0], [sym("set!"), sym("st"), 2], [sym("progn"), [sym("set!"), sym("dc"), [sym("and"), [sym("shr"), sym("e"), 4], 63]], xa_r5a_vp8l_eat([sym("and"), sym("e"), 15]), [sym("if"), [sym("u>="), sym("dc"), 40], [sym("set!"), sym("st"), 2], [sym("progn"), xa_r5a_vp8l_prefix(sym("dc"), sym("dv"), True), [sym("if"), [sym(">"), sym("dv"), 120], [sym("set!"), sym("dist"), [sym("-"), sym("dv"), 120]], [sym("let"), [[sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("pp")], [sym("-"), sym("dv"), 1]]]]], [sym("set!"), sym("dist"), [sym("+"), [sym("*"), [sym("shr"), sym("b"), 4], sym("w")], [sym("-"), 8, [sym("and"), sym("b"), 15]]]], [sym("if"), [sym("<"), sym("dist"), 1], [sym("set!"), sym("dist"), 1]]]], xa_r5a_vp8l_lz77()]]]]]]

# Decodes R (+4096), B (+8192) and A (+12288, after one reload) following literal green g and emits the pixel.
# local
def xa_r5a_vp8l_rba():
    return [sym("progn"), xa_r5a_vp8l_look(4096, None), [sym("if"), [sym("=="), sym("e"), 0], [sym("set!"), sym("st"), 2], [sym("let"), [[sym("r"), sym("i64"), [sym("and"), [sym("shr"), sym("e"), 16], 255]]], xa_r5a_vp8l_eat([sym("and"), sym("e"), 15]), xa_r5a_vp8l_look(8192, True), [sym("if"), [sym("=="), sym("e"), 0], [sym("set!"), sym("st"), 2], [sym("let"), [[sym("b"), sym("i64"), [sym("and"), sym("e"), 255]]], [sym("set!"), sym("q"), [sym("+"), sym("q"), [sym("and"), [sym("shr"), sym("e"), 8], 15]]], xa_r5a_vp8l_reload(), xa_r5a_vp8l_look(12288, None), [sym("if"), [sym("=="), sym("e"), 0], [sym("set!"), sym("st"), 2], [sym("progn"), [sym("set!"), sym("q"), [sym("+"), sym("q"), [sym("and"), sym("e"), 15]]], [sym("set!"), sym("px"), [sym("or"), [sym("and"), sym("e"), 4278190080], [sym("or"), [sym("shl"), sym("r"), 16], [sym("or"), [sym("shl"), sym("g"), 8], sym("b")]]]], xa_r5a_vp8l_emit()]]]]]]]

# Mode 1 (G-only + const RBA) and mode 2 (four 10-bit channel tables) pixel body.
# local
def xa_r5a_vp8l_m12():
    return [sym("progn"), xa_r5a_vp8l_look(0, None), [sym("if"), [sym("=="), sym("e"), 0], [sym("set!"), sym("st"), 2], [sym("progn"), [sym("set!"), sym("sym"), [sym("and"), [sym("shr"), sym("e"), 4], 4095]], xa_r5a_vp8l_eat([sym("and"), sym("e"), 15]), [sym("if"), [sym("u>="), sym("sym"), 256], xa_r5a_vp8l_copy(), [sym("let"), [[sym("g"), sym("i64"), sym("sym")]], [sym("if"), [sym("=="), sym("mode"), 1], [sym("progn"), [sym("set!"), sym("px"), [sym("or"), sym("cpx"), [sym("shl"), sym("g"), 8]]], xa_r5a_vp8l_emit()], xa_r5a_vp8l_rba()]]]]]]

# Mode 0 (fused G+R at +0, R at +4096, B + const alpha at +8192) pixel body (guards sym >= 256 & primary-only R fusion).
# local
def xa_r5a_vp8l_m0():
    return [sym("progn"), [sym("set!"), sym("e"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("vt")], [sym("shl"), [sym("and"), sym("bw"), 1023], 2]]]], [sym("let"), [[sym("g"), sym("i64"), -1], [sym("r"), sym("i64"), -1], [sym("sec"), sym("i64"), 0]], [sym("if"), [sym("and"), [sym("u<"), sym("e"), 16777216], [sym("=="), [sym("and"), sym("e"), 15], 15]], [sym("let*"), [[sym("sb"), sym("i64"), [sym("and"), [sym("shr"), sym("e"), 4], 7]], [sym("ix"), sym("i64"), [sym("+"), [sym("and"), [sym("shr"), sym("e"), 8], 65535], [sym("and"), [sym("shr"), sym("bw"), 10], [sym("-"), [sym("shl"), 1, sym("sb")], 1]]]]], [sym("set!"), sym("sec"), 1], [sym("if"), [sym("or"), [sym("<"), sym("sb"), 1], [sym(">"), sym("sb"), 5], [sym("u>="), sym("ix"), sym("sec_len")]], [sym("set!"), sym("e"), 0], [sym("set!"), sym("e"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("secp")], [sym("shl"), sym("ix"), 2]]]]]]], [sym("if"), [sym("=="), sym("e"), 0], [sym("set!"), sym("st"), 2], [sym("if"), [sym("!="), [sym("and"), sym("e"), 2147483648], 0], [sym("progn"), [sym("set!"), sym("sym"), [sym("and"), [sym("shr"), sym("e"), 4], 4095]], [sym("if"), [sym("u<"), sym("sym"), 256], [sym("set!"), sym("st"), 2], [sym("progn"), xa_r5a_vp8l_eat([sym("and"), sym("e"), 15]), xa_r5a_vp8l_copy()]]], [sym("progn"), [sym("set!"), sym("g"), [sym("and"), [sym("shr"), sym("e"), 8], 255]], [sym("if"), [sym("and"), [sym("=="), sym("sec"), 0], [sym("u>="), sym("e"), 16777216]], [sym("set!"), sym("r"), [sym("and"), [sym("shr"), sym("e"), 16], 255]]], xa_r5a_vp8l_eat([sym("and"), sym("e"), 15]), [sym("if"), [sym("<"), sym("r"), 0], [sym("progn"), xa_r5a_vp8l_look(4096, None), [sym("if"), [sym("=="), sym("e"), 0], [sym("set!"), sym("st"), 2], [sym("progn"), [sym("set!"), sym("r"), [sym("and"), [sym("shr"), sym("e"), 16], 255]], xa_r5a_vp8l_eat([sym("and"), sym("e"), 15])]]]], [sym("if"), [sym(">="), sym("r"), 0], [sym("progn"), xa_r5a_vp8l_look(8192, True), [sym("if"), [sym("=="), sym("e"), 0], [sym("set!"), sym("st"), 2], [sym("progn"), [sym("set!"), sym("q"), [sym("+"), sym("q"), [sym("and"), [sym("shr"), sym("e"), 8], 15]]], [sym("set!"), sym("px"), [sym("or"), [sym("and"), sym("e"), 4278190335], [sym("or"), [sym("shl"), sym("r"), 16], [sym("shl"), sym("g"), 8]]]], xa_r5a_vp8l_emit()]]]]]]]]]

# Selects the prefix group and run end for pixel i, or sets st=1 at image end / st=2 on bad gid.
# local
def xa_r5a_vp8l_tile():
    return [
        sym("if"),
        [sym("u>="), sym("i"), sym("n")],
        [sym("set!"), sym("st"), 1],
        [
            sym("let*"),
            [
                [sym("y"), sym("i64"), [sym("udiv"), sym("i"), sym("w")]],
                [sym("x"), sym("i64"), [sym("-"), sym("i"), [sym("*"), sym("y"), sym("w")]]],
                [sym("gid"), sym("i64"), 0]
            ],
            [
                sym("if"),
                [sym("=="), sym("sh"), 0],
                [sym("set!"), sym("tend"), sym("n")],
                [
                    sym("let"),
                    [[sym("xe"), sym("i64"), [sym("shl"), [sym("+"), [sym("shr"), sym("x"), sym("sh")], 1], sym("sh")]]],
                    [
                        sym("set!"),
                        sym("gid"),
                        [
                            sym("zext"),
                            sym("i64"),
                            [
                                sym("load"),
                                sym("i32"),
                                [sym("i64->ptr"), sym("pp")],
                                [
                                    sym("+"),
                                    sym("moff"),
                                    [
                                        sym("shl"),
                                        [
                                            sym("+"),
                                            [sym("*"), [sym("shr"), sym("y"), sym("sh")], sym("stride")],
                                            [sym("shr"), sym("x"), sym("sh")]
                                        ],
                                        2
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("set!"),
                        sym("tend"),
                        [
                            sym("+"),
                            [sym("-"), sym("i"), sym("x")],
                            [sym("if"), [sym("u<"), sym("xe"), sym("w")], sym("xe"), sym("w")]
                        ]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("u>="), sym("gid"), sym("cnt")],
                [sym("set!"), sym("st"), 2],
                [
                    sym("progn"),
                    [
                        sym("set!"),
                        sym("mode"),
                        [
                            sym("zext"),
                            sym("i64"),
                            [
                                sym("load"),
                                sym("i32"),
                                [sym("i64->ptr"), sym("pp")],
                                [sym("+"), 128, [sym("shl"), sym("gid"), 3]]
                            ]
                        ]
                    ],
                    [
                        sym("set!"),
                        sym("cpx"),
                        [
                            sym("zext"),
                            sym("i64"),
                            [
                                sym("load"),
                                sym("i32"),
                                [sym("i64->ptr"), sym("pp")],
                                [sym("+"), 132, [sym("shl"), sym("gid"), 3]]
                            ]
                        ]
                    ],
                    [
                        sym("set!"),
                        sym("vt"),
                        [sym("+"), sym("pp"), [sym("+"), sym("vtabs_off"), [sym("*"), sym("gid"), 20480]]]
                    ]
                ]
            ]
        ]
    ]

# Inlined AArch64 VP8L pixel-stream decoder body for `rt_w1r5_vp8l_dec_ext` (zero dead x86-64 template stub).
def xa_r5a_vp8l_port_body():
    return [sym("let*"), [[sym("stp"), sym("i64"), [sym("+"), sym("dp"), sym("st_off")]], [sym("p"), sym("i64"), sym("p0")], [sym("i"), sym("i64"), sym("i0")], [sym("n"), sym("i64"), sym("n0")], [sym("cb"), sym("i64"), sym("cb0")], [sym("w"), sym("i64"), sym("w0")], [sym("sh"), sym("i64"), sym("sh0")], [sym("stride"), sym("i64"), sym("str0")], [sym("sec_len"), sym("i64"), [sym("shr"), [sym("-"), sym("plen"), [sym("+"), sym("vtabs_off"), [sym("*"), sym("cnt"), 20480]]], 2]], [sym("secp"), sym("i64"), [sym("+"), sym("pp"), [sym("+"), sym("vtabs_off"), [sym("*"), sym("cnt"), 20480]]]], [sym("ccp"), sym("i64"), [sym("+"), sym("dp"), [sym("shl"), sym("n"), 2]]], [sym("ccsh"), sym("i64"), [sym("-"), 32, sym("cb")]], [sym("safe"), sym("i64"), [sym("shl"), [sym("-"), sym("send"), 16], 3]], [sym("st"), sym("i64"), 0], [sym("tend"), sym("i64"), 0], [sym("mode"), sym("i64"), 0], [sym("cpx"), sym("i64"), 0], [sym("vt"), sym("i64"), 0], [sym("q"), sym("i64"), 0], [sym("bw"), sym("i64"), 0], [sym("e"), sym("i64"), 0], [sym("sym"), sym("i64"), 0], [sym("px"), sym("i64"), 0]], [sym("while"), [sym("=="), sym("st"), 0], [sym("if"), [sym("u>="), sym("i"), sym("tend")], xa_r5a_vp8l_tile(), [sym("if"), [sym("u>"), sym("p"), sym("safe")], [sym("set!"), sym("st"), 1], [sym("progn"), [sym("set!"), sym("q"), sym("p")], xa_r5a_vp8l_reload(), [sym("if"), [sym("=="), sym("mode"), 0], xa_r5a_vp8l_m0(), xa_r5a_vp8l_m12()]]]]], [sym("let"), [[sym("y"), sym("i64"), [sym("udiv"), sym("i"), sym("w")]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stp")], 0, sym("p")], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stp")], 8, sym("i")], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stp")], 16, [sym("-"), sym("i"), [sym("*"), sym("y"), sym("w")]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stp")], 24, sym("y")], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stp")], 72, sym("st")]]]

