# [Alien pure view (python) | 89 fns, 0 structs | 0 effectful]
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
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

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
    __th_5 = xa_sba_s("v-mov 19 24;p0 19 16 20;p0 19 17 21;p0 19 18 22;r2 1328546816 19 19", __th_4)
    __th_6 = cons(xa_r4a_r2(nop, 28, 19), __th_5)
    __th_7 = xa_sba_s("v-mov 19 25;p0 19 16 26;p0 19 17 27;p0 19 18 24;r2 1328546816 19 19", __th_6)
    __th_8 = cons(xa_r4a_r2(nop, 29, 19), __th_7)
    __th_9 = xa_sba_s("v-mov 19 25;p0 19 16 24;p0 19 17 23;p0 19 18 31;r2 1328546816 19 19", __th_8)
    return cons(xa_r4a_r2(nop, 30, 19), __th_9)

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
    __th_4 = xa_sba_s("q2 3 30", __th_3)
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
    __th_2 = xa_sba_s(
        "ci 0 9;bc eq .Lq2G;ci 0 11;bc eq .Lq2H;ci 0 10;bc ne .Lq2;ci 5 13;bc eq .Lq2I;ci 5 3;bc eq .Lq2J;ci 5 4;bc ne .Lq11;l .Lq2J;ai 8 4 1;ub 8 8 1 63;ci 8 10;bc lo .Lq2;ci 4 20;bc lo .Lq2;si 6 8 2;ub 6 6 3 63;ub 6 6 60 59;si 7 4 4;ub 7 7 4 63;ub 7 7 60 59;cr 7 6;bc hs .Lq2K;mr 6 7;l .Lq2K;cz 6 .Lq2;ar 9 3 8;ar 10 9 8;ar 11 10 8;ai 2 2 2;mr 12 6;ci 5 3;bc eq .Lq2L;ai 1 1 8;b .Lq2M;l .Lq2L;ai 1 1 6;l .Lq2M",
        __th_1
    )
    __th_3 = xa_r5a_hoist_jpeg_ycc(__th_2)
    __th_4 = xa_sba_s(
        "mz 14 3 0;q8 26 14;q3 25 14;movn 14 2039 0;q3 27 14;movn 13 0 0;q3 24 13;mz 14 255 0;q8 19 14;l .Lq2N",
        __th_3
    )
    __th_5 = xa_r5a_fancy_ch(3, 9, 4, 5, True, __th_4)
    __th_6 = xa_r5a_fancy_ch(10, 11, 6, 7, True, __th_5)
    __th_7 = xa_sba_s("q7 0 2;q5 1 0;q1 0 0", __th_6)
    __th_8 = xa_r5a_jpeg_ycc8(0, 4, 6, __th_7)
    __th_9 = xa_sba_s("q2 16 28;q2 17 29;q2 18 30", __th_8)
    __th_10 = xa_r5a_jpeg_ycc8(1, 5, 7, __th_9)
    __th_11 = xa_sba_s(
        "q6 16 28;q6 17 29;q6 18 30;ci 5 4;bc eq .Lq2O;ru 1285505072;b .Lq2P;l .Lq2O;ru 1285488688;l .Lq2P;si 12 12 16;nz 12 .Lq2N;mr 0 6;b .Lq9;l .Lq2G;ci 5 3;bc eq .Lq2Q;ci 5 4;bc ne .Lq2;l .Lq2Q;ub 6 4 4 63;ub 6 6 60 59;cz 6 .Lq2;ar 9 3 4;mr 12 6",
        __th_10
    )
    __th_12 = xa_r5a_hoist_jpeg_ycc(__th_11)
    __th_13 = xa_sba_s(
        "mz 14 128 0;q3 26 14;mz 14 255 0;q8 19 14;l .Lq2R;q7 0 2;q5 1 0;q1 0 0;q7 4 3;q5 5 4;q1 4 4;v-sub h8 4 4 26;v-sub h8 5 5 26;q7 6 9;q5 7 6;q1 6 6;v-sub h8 6 6 26;v-sub h8 7 7 26",
        __th_12
    )
    __th_14 = xa_r5a_jpeg_ycc8(0, 4, 6, __th_13)
    __th_15 = xa_sba_s("q2 16 28;q2 17 29;q2 18 30", __th_14)
    __th_16 = xa_r5a_jpeg_ycc8(1, 5, 7, __th_15)
    return xa_sba_s(
        "q6 16 28;q6 17 29;q6 18 30;ci 5 4;bc eq .Lq2S;ru 1285505072;b .Lq2T;l .Lq2S;ru 1285488688;l .Lq2T;si 12 12 16;nz 12 .Lq2R;mr 0 6;b .Lq9",
        __th_16
    )

# Emit AArch64 NEON `flt 11 bpp=11` RGB24 -> 4:2:0 YCbCr strip pair (16px/iter, exact +1/+2 chroma bias).
# Entry: x1=y0p, x2=s0p, x3=s1p, x4=rb, x5=bpp, x15=fbm>>12 (bits 0..3=cr, bits 4..27=pw_s).
# local
def xa_r5a_color_rgb420_onto(acc):
    __th_1 = acc
    __th_2 = xa_sba_s(
        "l .Lq2H;ci 5 11;bc ne .Lq2;ub 17 4 4 63;ub 17 17 60 59;cz 17 .Lq2;si 31 31 64;ub 7 15 0 3;ub 8 15 4 27;ar 9 1 8;mul 10 7 8;sr 10 1 10;mul 11 7 8;sr 10 10 11;al 10 10 8 4;ub 11 8 1 63;mul 11 7 11;ar 10 10 11;al 11 10 8 2",
        __th_1
    )
    __th_3 = xa_r5a_hoist_rgb_ycc(__th_2)
    __th_4 = xa_sba_s("mr 12 17;l .Lq2U;mr 6 2;ru 1279279296", __th_3)
    __th_5 = xa_r5a_ycc_row8(None, 16, __th_4)
    __th_6 = xa_r5a_ycc_row8(True, 16, __th_5)
    __th_7 = xa_sba_s("sq 6 1 0;sq 7 31 0;mr 6 3;ru 1279279296", __th_6)
    __th_8 = xa_r5a_ycc_row8(None, 48, __th_7)
    __th_9 = xa_r5a_ycc_row8(True, 48, __th_8)
    return xa_sba_s(
        "sq 6 9 0;mz 14 1 0;movk 14 2 1;q9 19 14;lq 0 31 0;lq 1 31 16;lq 3 31 48;r2 1847601152 0 0;r2 1847601152 2 7;r3 1314948096 0 0 2;r3 1314948096 0 0 19;r2 252609536 0 0;str-d 0 10 0;r2 1847601152 1 1;r2 1847601152 3 3;r3 1314948096 1 1 3;r3 1314948096 1 1 19;r2 252609536 1 1;str-d 1 11 0;ai 1 1 16;ai 9 9 16;ai 2 2 48;ai 3 3 48;ai 10 10 8;ai 11 11 8;si 12 12 16;nz 12 .Lq2U;ai 31 31 64;mr 0 17;b .Lq9",
        __th_9
    )

# Helper: emit AArch64 block address & table setup for flt=16 modes 0..9 with fast `mode == 0` (4:2:0) branch.
# Leaves x14=bs, x15=qzz, x10=htab_dc directly in registers (zero per-block [sp+648/656/664/752] spills!).
# local
def xa_r5a_jdec_blk_addr(acc):
    __th_1 = acc
    return xa_sba_s(
        "l .Lq2W;lx 1 31 512;lx 7 31 616;lx 9 31 744;nz 9 .Lq6y;mz 14 8 0;ci 7 4;bc hs .Lq6z;al 6 19 26 4;ub 2 7 0 0;al 6 6 2 3;tbz 7 1 .Lqu;al 6 6 1 3;b .Lqu;l .Lq6z;al 6 19 26 3;al 6 6 1 4;ci 7 4;bc eq .Lq36;al 6 6 1 2;b .Lq36;l .Lq6y;ci 9 4;bc hs .Lq2X;ci 7 4;bc hs .Lq2Y;mz 10 4 0;sr 10 10 9;lv 0 26 10;ar 6 19 0;si 10 10 1;mz 14 1 0;lv 14 14 10;ub 2 7 0 0;lv 2 2 10;ar 6 6 2;ci 7 2;bc lo .Lqu;lv 2 1 10;ar 6 6 2;l .Lqu;sx 6 31 632;sx 1 31 640;sx 31 31 624;add-i12 15 21 4;mr 10 21;b .Lq2Z;l .Lq2X;ci 9 5;bc eq .Lq30;mz 10 3 0;ci 9 7;bc lo .Lq31;mz 10 9 0;sr 10 10 9;l .Lq31;mz 14 1 0;lv 14 14 10;lv 0 26 10;ar 6 19 0;cz 7 .Lqu;lv 2 1 10;ar 6 6 2;ci 7 1;bc eq .Lq32;ar 6 6 1;l .Lq32;ar 1 1 1;ai 7 7 3;b .Lqv;l .Lq30;mz 14 8 0;ci 7 2;bc hs .Lq33;al 6 19 26 4;al 6 6 7 3;b .Lqu;l .Lq33;al 6 19 26 3;al 6 6 1 3;ci 7 2;bc eq .Lq34;al 6 6 1 2;l .Lq34;ub 1 1 1 63;ai 7 7 2;b .Lqv;l .Lq2Y;mz 10 4 0;sr 10 10 9;lv 0 26 10;ar 6 19 0;lv 2 1 10;ar 6 6 2;ci 7 4;bc eq .Lq37;ar 6 6 1;l .Lq37;mz 14 1 0;lv 14 14 10;ar 1 1 1;b .Lqv;l .Lq36;ub 1 1 1 63;l .Lqv;sx 6 31 632;sx 1 31 640;si 7 7 3;sx 7 31 624;add-i12 15 21 4;ai 15 15 256;add-i12 10 21 2;l .Lq2Z",
        __th_1
    )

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

# Encode ARMv8 unaligned 128-bit load `ldur qVt, [xRn, #imm9]` (-256 <= imm9 <= 255).
# local
def xa_r5a_ldur_q(vt, rn, imm9, acc):
    return cons(
        [sym("raw-u32"), (1019215872 | (al_wrap(((imm9 & 511) << 12)) | (al_wrap((rn << 5)) | vt)))],
        acc
    )

# Hoist 32-bit SWAR 0xFF constants into x12 (0x01010101) and x13 (0x80808080).
# local
def xa_r5a_hoist_swar_ff(acc):
    return xa_sba_s("mz 12 257 0;movk 12 257 1;mz 13 32896 0;movk 13 32896 1", acc)

# Hoist 64-bit SWAR 0xFF constants into x12 (0x0101010101010101) and x13 (0x8080808080808080) for 48-bit baseline refill.
# local
def xa_r5a_hoist_swar_ff64(acc):
    return xa_sba_s(
        "mz 12 257 0;movk 12 257 1;movk 12 257 2;movk 12 257 3;mz 13 32896 0;movk 13 32896 1;movk 13 32896 2;movk 13 32896 3",
        acc
    )

# Save or restore callee-saved NEON d8..d15 at [sp+off .. off+56] (`op` = 'str-d or 'ldr-d).
# local
def xa_r5a_ldst_d8(op, off, k, acc):
    if (k >= 8):
        return acc
    else:
        return xa_r5a_ldst_d8(op, off, (k + 1), cons([op, (8 + k), 31, (off + (k * 8))], acc))

# Hoist all 11 IJG 8x8 FDCT .4s constants into v8..v15, v29..v31 ONCE per call (used by fdct8x8 and jenc).
# local
def xa_r5a_idct8_load_k(acc):
    __th_1 = acc
    __th_2 = xa_r5a_dup_s4(8, 4433, __th_1)
    __th_3 = xa_r5a_dup_s4(9, -10704, __th_2)
    __th_4 = xa_r5a_dup_s4(10, 10703, __th_3)
    __th_5 = xa_r5a_dup_s4(11, -11363, __th_4)
    __th_6 = xa_r5a_dup_s4(12, 9633, __th_5)
    __th_7 = xa_r5a_dup_s4(13, -6436, __th_6)
    __th_8 = xa_r5a_dup_s4(14, 2260, __th_7)
    __th_9 = xa_r5a_dup_s4(15, 2261, __th_8)
    __th_10 = xa_r5a_dup_s4(29, -11362, __th_9)
    __th_11 = xa_r5a_dup_s4(30, 6437, __th_10)
    return xa_r5a_dup_s4(31, -2259, __th_11)

# Pack all 11 signed 16-bit IJG 8x8 IDCT constants into just TWO NEON regs v8.8h and v9.8h (uses [sp+0..31] scratch).
# local
def xa_r5a_idct8_load_h8(acc):
    return xa_sba_s(
        "mz 14 4433 0;movk 14 54832 1;movk 14 10703 2;movk 14 54173 3;sx 14 31 0;mz 14 9633 0;movk 14 59100 1;movk 14 2260 2;movk 14 2261 3;sx 14 31 8;mz 14 54174 0;movk 14 6437 1;movk 14 63277 2;sx 14 31 16;sx 31 31 24;lq 8 31 0;lq 9 31 16",
        acc
    )

# Encode indexed widening multiply/acc `Vd.4s, Vn.4h/8h, Vm.h[idx]` (vm in 0..15; base = smull/smlal/smlsl lo/hi).
# local
def xa_r5a_me(base, vd, vn, vm, idx, acc):
    return cons(
        [
            sym("raw-u32"),
            (base | (al_wrap((((idx >> 1) & 1) << 21)) | (al_wrap(((idx & 1) << 20)) | (al_wrap((vm << 16)) | (al_wrap(((idx >> 2) << 11)) | (al_wrap((vn << 5)) | vd))))))
        ],
        acc
    )

# Emit 8 butterfly + narrow (`rshrn #11` in Pass 1 or `shrn #16` in Pass 2) ops from (v22..v25, v26..v29) -> v10..v17.
# local
def xa_r5a_idct8_bf_nar(nop, acc):
    __th_1 = acc
    __th_2 = xa_sba_s("a 30 22 29", __th_1)
    __th_3 = cons(xa_r4a_r2(nop, 10, 30), __th_2)
    __th_4 = xa_sba_s("s 30 22 29", __th_3)
    __th_5 = cons(xa_r4a_r2(nop, 17, 30), __th_4)
    __th_6 = xa_sba_s("a 30 24 28", __th_5)
    __th_7 = cons(xa_r4a_r2(nop, 11, 30), __th_6)
    __th_8 = xa_sba_s("s 30 24 28", __th_7)
    __th_9 = cons(xa_r4a_r2(nop, 16, 30), __th_8)
    __th_10 = xa_sba_s("a 30 25 27", __th_9)
    __th_11 = cons(xa_r4a_r2(nop, 12, 30), __th_10)
    __th_12 = xa_sba_s("s 30 25 27", __th_11)
    __th_13 = cons(xa_r4a_r2(nop, 15, 30), __th_12)
    __th_14 = xa_sba_s("a 30 23 26", __th_13)
    __th_15 = cons(xa_r4a_r2(nop, 13, 30), __th_14)
    __th_16 = xa_sba_s("s 30 23 26", __th_15)
    return cons(xa_r4a_r2(nop, 14, 30), __th_16)

# Emit one 4-col half (hi? = nil -> lo4, t -> hi4) of full 8x8 `smull/smlal` IDCT from v0..v7 -> v10..v17.
# local
def xa_r5a_idct8_full_half(hi_p, p2_p, acc):
    mu = (1329635328 if al_truthy(hi_p) else 255893504)
    ma = (1329602560 if al_truthy(hi_p) else 255860736)
    ms = (1329618944 if al_truthy(hi_p) else 255877120)
    sa = (1314914304 if al_truthy(hi_p) else 241172480)
    ss = (1314922496 if al_truthy(hi_p) else 241180672)
    nop = (
        (1326482432 if al_truthy(hi_p) else 252740608)
        if al_truthy(p2_p)
        else (1326812160 if al_truthy(hi_p) else 253070336)
    )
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
                                                                            xa_sba_s("a 22 18 21;s 23 18 21;a 24 19 20;s 25 19 20", __th_9)
                                                                    )(xa_r5a_me(ma, 21, 2, 8, 2, __th_8))
                                                            )(xa_r5a_me(mu, 21, 6, 8, 0, __th_7))
                                                    )(xa_r5a_me(ma, 20, 6, 8, 1, __th_6))
                                            )(xa_r5a_me(mu, 20, 2, 8, 0, __th_5))
                                    )(xa_sba_s("r2 1328370688 19 19", __th_4))
                            )(cons(xa_r4a_r3(ss, 19, 0, 4), __th_3))
                    )(xa_sba_s("r2 1328370688 18 18", __th_2))
            )(cons(xa_r4a_r3(sa, 18, 0, 4), __th_1))
    )(acc)
    a1 = (xa_sba_s("a 22 22 31;a 23 23 31;a 24 24 31;a 25 25 31", a0) if al_truthy(p2_p) else a0)
    __th_1 = a1
    __th_2 = xa_r5a_me(mu, 26, 7, 8, 3, __th_1)
    __th_3 = xa_r5a_me(ma, 26, 5, 8, 4, __th_2)
    __th_4 = xa_r5a_me(ma, 26, 3, 8, 5, __th_3)
    __th_5 = xa_r5a_me(ma, 26, 1, 8, 6, __th_4)
    __th_6 = xa_r5a_me(mu, 27, 7, 8, 4, __th_5)
    __th_7 = xa_r5a_me(ma, 27, 5, 8, 7, __th_6)
    __th_8 = xa_r5a_me(ma, 27, 3, 9, 0, __th_7)
    __th_9 = xa_r5a_me(ma, 27, 1, 9, 1, __th_8)
    __th_10 = xa_r5a_me(mu, 28, 7, 8, 5, __th_9)
    __th_11 = xa_r5a_me(ma, 28, 5, 9, 0, __th_10)
    __th_12 = xa_r5a_me(ma, 28, 3, 9, 2, __th_11)
    __th_13 = xa_r5a_me(ma, 28, 1, 8, 4, __th_12)
    __th_14 = xa_r5a_me(mu, 29, 7, 8, 6, __th_13)
    __th_15 = xa_r5a_me(ma, 29, 5, 9, 1, __th_14)
    __th_16 = xa_r5a_me(ma, 29, 3, 8, 4, __th_15)
    __th_17 = xa_r5a_me(ms, 29, 1, 8, 3, __th_16)
    return xa_r5a_idct8_bf_nar(nop, __th_17)

# Emit one 4-col half of 4x4-sparse (`r4..r7 == 0`) 8x8 `smull/smlal` IDCT from v0..v3 -> v10..v17.
# local
def xa_r5a_idct8_sp4_half(hi_p, p2_p, acc):
    mu = (1329635328 if al_truthy(hi_p) else 255893504)
    ma = (1329602560 if al_truthy(hi_p) else 255860736)
    ms = (1329618944 if al_truthy(hi_p) else 255877120)
    sx = (1326490624 if al_truthy(hi_p) else 252748800)
    nop = (
        (1326482432 if al_truthy(hi_p) else 252740608)
        if al_truthy(p2_p)
        else (1326812160 if al_truthy(hi_p) else 253070336)
    )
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
                                            xa_sba_s("a 22 18 21;s 23 18 21;a 24 18 20;s 25 18 20", __th_5)
                                    )(xa_r5a_me(mu, 21, 2, 8, 2, __th_4))
                            )(xa_r5a_me(mu, 20, 2, 8, 0, __th_3))
                    )(xa_sba_s("r2 1328370688 18 18", __th_2))
            )(cons(xa_r4a_r2(sx, 18, 0), __th_1))
    )(acc)
    a1 = (xa_sba_s("a 22 22 31;a 23 23 31;a 24 24 31;a 25 25 31", a0) if al_truthy(p2_p) else a0)
    __th_1 = a1
    __th_2 = xa_r5a_me(mu, 26, 3, 8, 5, __th_1)
    __th_3 = xa_r5a_me(ma, 26, 1, 8, 6, __th_2)
    __th_4 = xa_r5a_me(mu, 27, 3, 9, 0, __th_3)
    __th_5 = xa_r5a_me(ma, 27, 1, 9, 1, __th_4)
    __th_6 = xa_r5a_me(mu, 28, 3, 9, 2, __th_5)
    __th_7 = xa_r5a_me(ma, 28, 1, 8, 4, __th_6)
    __th_8 = xa_r5a_me(mu, 29, 3, 8, 4, __th_7)
    __th_9 = xa_r5a_me(ms, 29, 1, 8, 3, __th_8)
    return xa_r5a_idct8_bf_nar(nop, __th_9)

# Emit in-register 8x4 -> 4x8 i16 transpose (v10..v17 low 4h -> v0..v3 full 8h; 20 ops, zero stack!).
# local
def xa_r5a_trn8x4_i16(acc):
    __th_1 = acc
    __th_2 = xa_sba_s(
        "r3 239085568 18 10 11;r3 239101952 19 10 11;r3 239085568 20 12 13;r3 239101952 21 12 13",
        __th_1
    )
    __th_3 = xa_sba_s(
        "r3 239085568 22 14 15;r3 239101952 23 14 15;r3 239085568 24 16 17;r3 239101952 25 16 17",
        __th_2
    )
    __th_4 = xa_sba_s(
        "r3 243279872 26 18 20;r3 243279872 27 22 24;r3 243279872 28 19 21;r3 243279872 29 23 25",
        __th_3
    )
    __th_5 = xa_sba_s(
        "r3 243296256 4 18 20;r3 243296256 5 22 24;r3 243296256 6 19 21;r3 243296256 7 23 25",
        __th_4
    )
    return xa_sba_s(
        "r3 1321216000 0 26 27;r3 1321216000 1 28 29;r3 1321216000 2 4 5;r3 1321216000 3 6 7",
        __th_5
    )

# Emit 8 rows of `sqshrun.8b v[r], v[r], #2; str d[r], [x0]` + stride advance `x0 += x1`.
# local
def xa_r5a_idct8_st8_rows(r, acc):
    if (r >= 8):
        return acc
    else:
        a0 = (
            lambda __th_1:
                (lambda __th_2: cons([sym("str-d"), r, 0, 0], __th_2))(cons(xa_r4a_r2(789480448, r, r), __th_1))
        )(acc)
        return xa_r5a_idct8_st8_rows((r + 1), (xa_sba_s("ar 0 0 1", a0) if (r < 7) else a0))

# Emit 8 loads of 16-bit halfwords from `[x2 + step*r]` into lane 0 of `v0..v7` (step = 16 for col0, 2 for row0).
# local
def xa_r5a_ldh8_x2(step, r, acc):
    if (r >= 8):
        return acc
    else:
        return xa_r5a_ldh8_x2(step, (r + 1), cons([sym("raw-u32"), (2101346368 | (al_wrap((((r * step) >> 1) << 10)) | r))], acc))

# Emit 8 rows of `dup v1.8b, v0.b[r]; str d1, [x0]` (+ `x0 += x1`) for col0-only blocks.
# local
def xa_r5a_st8_col0(r, acc):
    if (r >= 8):
        return acc
    else:
        a0 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        cons([sym("str-d"), 1, 0, 0], __th_2)
                )(cons([sym("raw-u32"), (234882049 | al_wrap(((al_wrap((r << 1)) | 1) << 16)))], __th_1))
        )(acc)
        return xa_r5a_st8_col0((r + 1), (xa_sba_s("ar 0 0 1", a0) if (r < 7) else a0))

# Emit 8 identical row stores `str d0, [x0]` (+ `x0 += x1`) for row0-only blocks.
# local
def xa_r5a_st8_row0(r, acc):
    if (r >= 8):
        return acc
    else:
        a0 = cons([sym("str-d"), 0, 0, 0], acc)
        return xa_r5a_st8_row0((r + 1), (xa_sba_s("ar 0 0 1", a0) if (r < 7) else a0))

# Pack lane 0 of `v10..v17` into `v0.8h` in 7 NEON transpose instructions.
# local
def xa_r5a_pack_l0_h8(acc):
    return xa_sba_s(
        "r3 239085568 18 10 11;r3 239085568 19 12 13;r3 239085568 20 14 15;r3 239085568 21 16 17;r3 243279872 18 18 19;r3 243279872 20 20 21;r3 1321216000 0 18 20",
        acc
    )

# Emit zero-stack in-register NEON 8x8 IDCT family: `.Lqw` (full), `.Lqw_t4` (top-4 rows), `.Lqw4` (4x4),
# `.Lqw_l4` (left-4 cols), `.Lqw_c0` (col 0 only), `.Lqw_r0` (row 0 only), sharing `.Lqw_p2`/`.Lqw4_p2`/`.Lqw_fin`!
# local
def xa_r5a_idct8_inreg_onto(acc):
    __th_1 = acc
    __th_2 = xa_sba_s("l .Lqw", __th_1)
    __th_3 = xa_r5a_ldq8(0, 2, 0, 0, __th_2)
    __th_4 = xa_r5a_idct8_full_half(None, None, __th_3)
    __th_5 = xa_r5a_idct8_full_half(True, None, __th_4)
    __th_6 = xa_sba_s("l .Lqw_p2", __th_5)
    __th_7 = xa_r5a_trn8x8_i16(10, 0, __th_6)
    __th_8 = xa_sba_s("mz 14 514 1;q9 31 14", __th_7)
    __th_9 = xa_r5a_idct8_full_half(None, True, __th_8)
    __th_10 = xa_r5a_idct8_full_half(True, True, __th_9)
    __th_11 = xa_sba_s("l .Lqw_fin", __th_10)
    __th_12 = xa_r5a_trn8x8_i16(10, 0, __th_11)
    __th_13 = xa_r5a_idct8_st8_rows(0, __th_12)
    __th_14 = xa_sba_s("ret;l .Lqw_t4;lq 0 2 0;lq 1 2 16;lq 2 2 32;lq 3 2 48", __th_13)
    __th_15 = xa_r5a_idct8_sp4_half(None, None, __th_14)
    __th_16 = xa_r5a_idct8_sp4_half(True, None, __th_15)
    __th_17 = xa_sba_s("b .Lqw_p2;l .Lqw4;ldr-d 0 2 0;ldr-d 1 2 16;ldr-d 2 2 32;ldr-d 3 2 48", __th_16)
    __th_18 = xa_r5a_idct8_sp4_half(None, None, __th_17)
    __th_19 = xa_sba_s("l .Lqw4_p2", __th_18)
    __th_20 = xa_r5a_trn8x4_i16(__th_19)
    __th_21 = xa_sba_s("mz 14 514 1;q9 31 14", __th_20)
    __th_22 = xa_r5a_idct8_sp4_half(None, True, __th_21)
    __th_23 = xa_r5a_idct8_sp4_half(True, True, __th_22)
    __th_24 = xa_sba_s(
        "b .Lqw_fin;l .Lqw_l4;ldr-d 0 2 0;ldr-d 1 2 16;ldr-d 2 2 32;ldr-d 3 2 48;ldr-d 4 2 64;ldr-d 5 2 80;ldr-d 6 2 96;ldr-d 7 2 112",
        __th_23
    )
    __th_25 = xa_r5a_idct8_full_half(None, None, __th_24)
    __th_26 = xa_sba_s("b .Lqw4_p2;l .Lqw_c0", __th_25)
    __th_27 = xa_r5a_ldh8_x2(16, 0, __th_26)
    __th_28 = xa_r5a_idct8_full_half(None, None, __th_27)
    __th_29 = xa_r5a_pack_l0_h8(__th_28)
    __th_30 = xa_sba_s(
        "qb 1 0;qc 2 0;r2 253463552 0 1;r2 1327205376 0 2;mz 14 128 0;q3 1 14;v-add h8 0 0 1;q2 0 0",
        __th_29
    )
    __th_31 = xa_r5a_st8_col0(0, __th_30)
    __th_32 = xa_sba_s("ret;l .Lqw_r0", __th_31)
    __th_33 = xa_r5a_ldh8_x2(2, 0, __th_32)
    __th_34 = xa_sba_s("mz 14 32768 0;movk 14 128 1;q9 31 14", __th_33)
    __th_35 = xa_r5a_idct8_full_half(None, True, __th_34)
    __th_36 = xa_r5a_pack_l0_h8(__th_35)
    __th_37 = xa_sba_s("q2 0 0", __th_36)
    __th_38 = xa_r5a_st8_row0(0, __th_37)
    return xa_sba_s("ret", __th_38)

# Stage 1 of 8x8 i16 transpose: 4 pairs of trn1/trn2 .8h.
# local
def xa_r5a_trn8_s1(s, d, k, acc):
    if (k >= 8):
        return acc
    else:
        return xa_r5a_trn8_s1(s, d, (k + 2), cons(
            xa_r4a_r3(1312843776, (d + k + 1), (s + k), (s + k + 1)),
            cons(xa_r4a_r3(1312827392, (d + k), (s + k), (s + k + 1)), acc)
        ))

# Stage 2 of 8x8 i16 transpose: 2 quads of trn1/trn2 .4s.
# local
def xa_r5a_trn8_s2(s, d, k, acc):
    if (k >= 8):
        return acc
    else:
        return xa_r5a_trn8_s2(s, d, (k + 4), (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        cons(xa_r4a_r3(1317038080, (d + k + 3), (s + k + 1), (s + k + 3)), __th_4)
                                )(cons(xa_r4a_r3(1317038080, (d + k + 2), (s + k), (s + k + 2)), __th_3))
                        )(cons(xa_r4a_r3(1317021696, (d + k + 1), (s + k + 1), (s + k + 3)), __th_2))
                )(cons(xa_r4a_r3(1317021696, (d + k), (s + k), (s + k + 2)), __th_1))
        )(acc))

# Stage 3 of 8x8 i16 transpose: 4 pairs of trn1/trn2 .2d.
# local
def xa_r5a_trn8_s3(s, d, k, acc):
    if (k >= 4):
        return acc
    else:
        return xa_r5a_trn8_s3(s, d, (k + 1), cons(
            xa_r4a_r3(1321232384, (d + k + 4), (s + k), (s + k + 4)),
            cons(xa_r4a_r3(1321216000, (d + k), (s + k), (s + k + 4)), acc)
        ))

# Emit in-register 8x8 i16 NEON transpose from v[src..src+7] -> v[dst..dst+7] (24 ops, zero extra regs!).
# local
def xa_r5a_trn8x8_i16(src, dst, acc):
    __th_1 = acc
    __th_2 = xa_r5a_trn8_s1(src, dst, 0, __th_1)
    __th_3 = xa_r5a_trn8_s2(dst, src, 0, __th_2)
    return xa_r5a_trn8_s3(src, dst, 0, __th_3)

# Emit shared byte-by-byte slow JPEG bitbuffer refill subroutine `.Lqm` (x2=send_ptr, x22=src, x24=bb, x25=bc).
# local
def xa_r5a_jdec_slow_refill_onto(acc):
    return xa_sba_s(
        "l .Lqm;ci 25 52;bc hi .Lq06;cr 22 2;bc hs .Lq06;lb 0 22 0;ai 22 22 1;ci 0 255;bc ne .Lq38;cr 22 2;bc hs .Lq07;lb 6 22 0;nz 6 .Lq07;ai 22 22 1;l .Lq38;mz 1 56 0;sr 1 1 25;lv 0 0 1;or 24 24 0;ai 25 25 8;b .Lqm;l .Lq07;si 22 22 1;l .Lq06;ret",
        acc
    )

# Emit one unaligned diagonal pair load + ext for 15-diagonal NEON inverse zigzag.
# local
def xa_r5a_izz_pair(base, dst, lo, hi, imm, acc):
    __th_1 = acc
    __th_2 = xa_r5a_ldur_q(0, 31, (base + lo), __th_1)
    __th_3 = xa_r5a_ldur_q(1, 31, (base + hi), __th_2)
    return cons([sym("v-ext"), dst, 0, 1, imm], __th_3)

# Cyclic left-rotate transposed rows v[r] by 2*r bytes and store to [sp+out+16*r] (r=1..7).
# local
def xa_r5a_izz_rot_st(out, r, acc):
    if (r >= 8):
        return acc
    else:
        return xa_r5a_izz_rot_st(out, (r + 1), cons([sym("str-q"), r, 31, (out + (r * 16))], cons([sym("v-ext"), r, r, r, (r * 2)], acc)))

# Emit 15-diagonal in-register NEON 8x8 i16 inverse zigzag from [sp+base..base+127] -> [sp+out..out+127] (preserves v8..v15,v29..v31!).
# local
def xa_r5a_izz16_load(base, out, acc):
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
                                                                                    (lambda __th_11: cons([sym("str-q"), 0, 31, out], __th_11))(xa_r5a_trn8x8_i16(16, 0, __th_10))
                                                                            )(xa_sba_s(
                                                                                    "r2 1314916352 16 16;v-ext 16 16 16 8;r2 1314916352 18 18;v-ext 18 18 18 8;r2 1314916352 20 20;v-ext 20 20 20 8;r2 1314916352 22 22;v-ext 22 22 22 8",
                                                                                    __th_9
                                                                                ))
                                                                    )(xa_r5a_ldur_q(23, 31, (base + 56), __th_8))
                                                            )(xa_r5a_izz_pair(base, 22, 112, 42, 14, __th_7))
                                                    )(xa_r5a_izz_pair(base, 21, 26, 122, 4, __th_6))
                                            )(xa_r5a_izz_pair(base, 20, 106, 20, 10, __th_5))
                                    )(xa_r5a_izz_pair(base, 19, 4, 108, 8, __th_4))
                            )(xa_r5a_izz_pair(base, 18, 92, 6, 6, __th_3))
                    )(xa_r5a_izz_pair(base, 17, -10, 86, 12, __th_2))
            )(xa_r5a_izz_pair(base, 16, 70, 0, 2, __th_1))
    )(acc)
    return xa_r5a_izz_rot_st(out, 1, a1)

# Emit 8 consecutive ldr-q instructions loading v[v0..v0+7] from [rn + off + 16*k].
# local
def xa_r5a_ldq8(v0, rn, off, k, acc):
    if (k >= 8):
        return acc
    else:
        return xa_r5a_ldq8(v0, rn, off, (k + 1), cons([sym("ldr-q"), (v0 + k), rn, (off + (k * 16))], acc))

# Emit 8 consecutive str-q storing v[v0..v0+7] to [rn + off + 16*k].
# local
def xa_r5a_stq8(v0, rn, off, k, acc):
    if (k >= 8):
        return acc
    else:
        return xa_r5a_stq8(v0, rn, off, (k + 1), cons([sym("str-q"), (v0 + k), rn, (off + (k * 16))], acc))

# Emit save or restore of callee-saved x19..x27 + x30 at [sp+off .. off+72] (`op` = 'str-x or 'ldr-x).
# local
def xa_r5a_ldst_x19(op, off, k, acc):
    if (k >= 9):
        return cons([op, 30, 31, (off + 72)], acc)
    else:
        return xa_r5a_ldst_x19(op, off, (k + 1), cons([op, (19 + k), 31, (off + (k * 8))], acc))

# Emit NEON 4x4 IDCT clamp-and-store ([sp+0,32,64,96] -> [x0], stride x1, 4x str-s).
# local
def xa_r5a_idct_st4(acc):
    b0 = xa_r5a_trn4x4((lambda __th_1: xa_sba_s("lq 0 31 0;lq 1 31 32;lq 2 31 64;lq 3 31 96", __th_1))(acc), 0, 1, 2, 3, 4, 5, 6, 7)
    r4 = (lambda a, vr: (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            xa_sba_s("q2 20 20;ru 3170893844;ar 0 0 1", __th_3)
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
                xa_sba_s(
                    "ldr-d 0 6 0;ar 6 6 8;ldr-d 1 6 0;ar 6 6 8;ldr-d 2 6 0;ar 6 6 8;ldr-d 3 6 0;ar 6 6 8;q1 0 0;q1 1 1;q1 2 2;q1 3 3;v-sub h8 0 0 26;v-sub h8 1 1 26;v-sub h8 2 2 26;v-sub h8 3 3 26;qc 16 0;qc 17 1;qc 18 2;qc 19 3;qb 0 0;qb 1 1;qb 2 2;qb 3 3",
                    __th_1
                )
        )(a)))
    return half(half((lambda __th_1: xa_sba_s("mz 10 128 0;q3 26 10", __th_1))(acc), 256, 384), 272, 400)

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
                                                    xa_sba_s(
                                                        "ai 8 31 256;v-movi0 0;ru 2902458624;ru 2902524160;ru 2902589696;ru 2902655232;l .Lq3b;lx 1 31 520;cr 26 1;bc hs .Lq3c;sx 22 31 544;sx 24 31 552;sx 25 31 560;lx 0 31 592;sx 0 31 568;lx 0 31 600;sx 0 31 576;lx 0 31 608;sx 0 31 584;mz 0 0 0;sx 0 31 616",
                                                        __th_6
                                                    )
                                            )(xa_r5a_idct8_load_h8(__th_5))
                                    )(xa_r5a_hoist_swar_ff64(__th_4))
                            )(xa_sba_s(
                                    "mr 19 1;mr 20 2;mr 21 3;ub 0 15 0 3;sx 0 31 744;ub 0 15 4 27;sx 0 31 512;ub 0 15 28 51;sx 0 31 520;ar 8 19 4;sx 8 31 528;lx 22 8 0;ar 22 20 22;lx 24 8 8;lx 25 8 16;nz 25 .Lq39;mz 24 0 0;b .Lq3a;l .Lq39;neg-r 1 25;lv 24 24 1;l .Lq3a;lx 0 8 24;sx 0 31 592;lx 0 8 32;sx 0 31 600;lx 0 8 40;sx 0 31 608;lx 0 8 56;ar 0 20 0;sx 0 31 536;si 23 0 8;mz 26 0 0",
                                    __th_3
                                ))
                    )(xa_r5a_ldst_d8(sym("str-d"), 768, 0, __th_2))
            )(xa_sba_s(
                    "l .Lq1f;si 31 31 832;sx 27 31 672;sx 19 31 680;sx 20 31 688;sx 21 31 696;sx 22 31 704;sx 23 31 712;sx 24 31 720;sx 25 31 728;sx 26 31 736;sx 30 31 760",
                    __th_1
                ))
    )(acc))
    a1 = xa_r5a_jdec_huff(a0)
    a2 = xa_sba_s(
        "nz 17 .Lq3d;ai 6 16 63;cz 6 .Lq6t;ldr-h 0 8 0;sb 0 0 0 15;sb 6 27 0 15;cr 0 6;bc ne .Lq3d;l .Lq6t;ai 0 27 4;sb 0 0 3 63;ai 0 0 128;ci 0 0;bc ge .Lq3e;mz 0 0 0;l .Lq3e;ci 0 255;bc le .Lq3f;mz 0 255 0;l .Lq3f;q8 0 0;lx 6 31 632;lx 1 31 640;mr 7 14;ci 7 1;bc ne .Lq3g;str-b 0 6 0;b .Lqd;l .Lq3g;ci 7 8;bc eq .Lq08;orr-r-lsl 0 0 0 8;ci 7 2;bc ne .Lq3h;str-h 0 6 0;ar 6 6 1;str-h 0 6 0;b .Lqd;l .Lq3h;orr-r-lsl 0 0 0 16;sw 0 6 0;ar 6 6 1;sw 0 6 0;ar 6 6 1;sw 0 6 0;ar 6 6 1;sw 0 6 0;b .Lqd;l .Lq08;str-d 0 6 0;ar 6 6 1;si 7 7 1;nz 7 .Lq08;b .Lqd;l .Lq3d;ai 11 27 1024;ci 11 2047;bc hi .Lq1;ci 14 8;bc ne .Lq3i;lx 0 31 632;lx 1 31 640;mr 2 8;tst-bm 17 63 2;bc eq .Lq6u;tst-bm 17 60 2;bc eq .Lq6v;tbnz 17 3 .Lq6w;tbnz 17 6 .Lq6x;bl .Lqw4;v-movi0 0;ru 2902458624;ru 2902524160;b .Lqd;l .Lq6u;bl .Lqw_c0;b .Lq6z0;l .Lq6v;bl .Lqw_r0;v-movi0 0;sq 0 8 0;b .Lqd;l .Lq6x;bl .Lqw_l4;b .Lq6z1;l .Lq6w;tbnz 17 6 .Lq6h;bl .Lqw_t4;v-movi0 0;ru 2902458624;ru 2902524160;b .Lqd;l .Lq6h;bl .Lqw;l .Lq6z1;v-movi0 0;ru 2902458624;ru 2902524160;ru 2902589696;ru 2902655232;b .Lqd;l .Lq6z0;v-movi0 0;ru 2902458624;ru 2902524160;tbz 17 6 .Lqd;ru 2902589696;ru 2902655232;b .Lqd;l .Lq3i;sx 14 31 752;mz 6 7 0;l .Lq3j;al 11 8 6 4;lq 0 11 0;qb 1 0;qc 2 0;al 11 8 6 5;sq 1 11 0;sq 2 11 16;cz 6 .Lq3k;si 6 6 1;b .Lq3j;l .Lq3k;ci 14 2;bc eq .Lq3l",
        a1
    )
    a3 = xa_r5a_idct2_pass_onto(
        xa_sba_s("b .Lq3m;l .Lq3l", xa_r5a_idct4_pass_onto(a2, ".Lq5P", 32, 2048, 12)),
        ".Lq5Q",
        32,
        4096,
        13
    )
    a4 = xa_sba_s(
        "ci 14 2;bc eq .Lq3n",
        xa_r5a_trn_quad(xa_r5a_trn_quad(xa_sba_s("l .Lq3m;lx 14 31 752", a3), 0, 256), 16, 384)
    )
    a5 = xa_r5a_idct2_pass_onto(
        xa_sba_s("b .Lq3o;l .Lq3n", xa_r5a_idct4_pass_onto(a4, ".Lq5R", 16, 262144, 19)),
        ".Lq5S",
        16,
        524288,
        20
    )
    __th_1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            xa_sba_s("lx 0 31 632;lx 1 31 640;lx 14 31 752;ci 14 2;bc eq .Lq3p", __th_3)
                    )(xa_r5a_dup_s4(27, 128, __th_2))
            )(xa_sba_s("l .Lq3o", __th_1))
    )(a5)
    __th_2 = xa_r5a_idct_st4(__th_1)
    __th_3 = xa_sba_s(
        "b .Lq6j;l .Lq3p;lq 0 31 0;lq 1 31 32;p4 2 0 1;p5 3 0 1;a 2 2 27;a 3 3 27;r2 241256448 20 2;r2 1314998272 20 3;q2 20 20;str-d 20 31 0;ldr-h 10 31 0;str-h 10 0 0;ar 0 0 1;ldr-h 10 31 4;str-h 10 0 0;l .Lq6j;v-movi0 0;ru 2902458624;ru 2902524160;ru 2902589696;ru 2902655232;l .Lqd;lx 9 31 744;mz 0 6 0;ci 9 4;bc lo .Lqx;mz 0 3 0;ci 9 5;bc ne .Lq3q;mz 0 4 0;b .Lqx;l .Lq3q;ci 9 6;bc ne .Lqx;mz 0 1 0;l .Lqx;lx 7 31 616;ai 7 7 1;sx 7 31 616;cr 7 0;bc lo .Lq2W;ai 26 26 1;b .Lq3b;l .Lq1;lx 22 31 544;lx 24 31 552;lx 25 31 560;lx 0 31 568;sx 0 31 592;lx 0 31 576;sx 0 31 600;lx 0 31 584;sx 0 31 608;mz 7 1 0;b .Lq3r;l .Lq3c;mz 7 0 0;l .Lq3r;nz 25 .Lq3s;mz 24 0 0;b .Lq3t;l .Lq3s;neg-r 1 25;lsrv 24 24 1;l .Lq3t;lx 8 31 528;sr 22 22 20;sx 22 8 0;sx 24 8 8;sx 25 8 16;lx 0 31 592;sx 0 8 24;lx 0 31 600;sx 0 8 32;lx 0 31 608;sx 0 8 40;sx 26 8 48;sx 7 8 56;lx 27 31 672;lx 19 31 680;lx 20 31 688;lx 21 31 696;lx 22 31 704;lx 23 31 712;lx 24 31 720;lx 25 31 728;lx 26 31 736;lx 30 31 760",
        __th_2
    )
    __th_4 = xa_r5a_ldst_d8(sym("ldr-d"), 768, 0, __th_3)
    return xa_sba_s("ai 31 31 832;mz 0 1 0;b .Lqj", __th_4)

# Emit inline NEON 16x16 RGB24 -> 384B L1 stack [sp+640..1023] (Y[256]|Cb[64]|Cr[64]) for flt 15 mode=11.
# local
def xa_r5a_jenc_rgb16(acc):
    __th_1 = acc
    __th_2 = xa_r5a_hoist_rgb_ycc(__th_1)
    __th_3 = xa_sba_s(
        "al 6 26 26 1;al 6 20 6 4;lx 8 31 1032;ai 9 31 640;ai 10 31 896;ai 11 31 960;mz 12 8 0;l .Lq3u;ru 1279279296",
        __th_2
    )
    __th_4 = xa_r5a_ycc_row8(None, 16, __th_3)
    __th_5 = xa_r5a_ycc_row8(True, 16, __th_4)
    __th_6 = xa_sba_s("sq 6 9 0;sq 7 31 0;ar 6 6 8;ru 1279279296", __th_5)
    __th_7 = xa_r5a_ycc_row8(None, 48, __th_6)
    __th_8 = xa_r5a_ycc_row8(True, 48, __th_7)
    return xa_sba_s(
        "sq 6 9 16;ar 6 6 8;ai 9 9 32;mz 14 1 0;movk 14 2 1;q9 19 14;lq 0 31 0;lq 1 31 16;lq 3 31 48;r2 1847601152 0 0;r2 1847601152 2 7;r3 1314948096 0 0 2;r3 1314948096 0 0 19;r2 252609536 0 0;str-d 0 10 0;r2 1847601152 1 1;r2 1847601152 3 3;r3 1314948096 1 1 3;r3 1314948096 1 1 19;r2 252609536 1 1;str-d 1 11 0;ai 10 10 8;ai 11 11 8;si 12 12 1;nz 12 .Lq3u;b .Lqy",
        __th_8
    )

# Emit inline NEON 8x8 RGB24 -> 192B L1 stack [sp+640..831] (Y[64]|Cb[64]|Cr[64]) for flt 15 mode=13 (exact 24B/row ld3!).
# local
def xa_r5a_jenc_rgb8(acc):
    __th_1 = acc
    __th_2 = xa_sba_s("l .Lq3w", __th_1)
    __th_3 = xa_r5a_hoist_rgb_ycc(__th_2)
    __th_4 = xa_sba_s(
        "al 6 26 26 1;al 6 20 6 3;lx 8 31 1032;ai 9 31 640;ai 10 31 704;ai 11 31 768;mz 12 8 0;l .Lq3x;ru 205537472;q1 3 0;q1 4 1;q1 5 2",
        __th_3
    )
    __th_5 = xa_r5a_ycc4_half(None, __th_4)
    __th_6 = xa_r5a_ycc4_half(True, __th_5)
    return xa_sba_s(
        "q2 6 28;str-d 6 9 0;q2 7 29;str-d 7 10 0;q2 3 30;str-d 3 11 0;ar 6 6 8;ai 9 9 8;ai 10 10 8;ai 11 11 8;si 12 12 1;nz 12 .Lq3x;b .Lqy",
        __th_6
    )

# Emit 4-wide NEON quantization + early-exit zigzag scatter for 64 FDCT s32 coeffs at [sp+0..255] -> [sp+512..639] + x27.
# local
def xa_r5a_jenc_quant_neon(acc):
    __th_1 = acc
    return xa_sba_s(
        "lx 0 31 1064;mr 10 21;cz 0 .Lq3y;ai 10 10 384;l .Lq3y;ai 8 21 1600;ai 9 31 512;ai 7 31 0;mz 15 1 0;mz 27 0 0;mz 6 0 0;l .Lq3z;lq 0 7 0;al 11 10 6 1;ldr-d 2 11 0;ldr-d 3 11 128;ldr-d 4 11 256;r2 789619712 2 2;r2 789619712 3 3;r2 789619712 4 4;v-sshr s4 5 0 31;e 1 0 5;s 1 1 5;a 1 1 2;u 1 1 1;m 1 1 3;u 1 1 16;m 1 1 4;u 1 1 16;e 1 1 5;s 1 1 5;r2 241248256 1 1;fmov-xd 0 1;cz 0 .Lq3A;mr 11 6;l .Lq3B;ub 1 0 0 15;cz 1 .Lq3C;ldr-rb 12 8 11 0;str-rh 1 9 12 1;lv 14 15 12;or 27 27 14;l .Lq3C;ub 0 0 16 63;ai 11 11 1;nz 0 .Lq3B;l .Lq3A;ai 7 7 16;ai 6 6 4;ci 6 64;bc lo .Lq3z",
        __th_1
    )

# Emit AArch64 Pass-1 Opt-Huffman u32 tokens + histogram increments (modes 4/5/15) with branchless sign-magnitude.
# local
def xa_r5a_jenc_tok(acc):
    __th_1 = acc
    return xa_sba_s(
        "l .Lq3D;ai 12 19 64;mz 0 0 0;ub 11 27 0 0;cz 11 .Lq3E;ldr-h 0 31 512;sb 0 0 0 15;l .Lq3E;lx 7 31 1064;ai 11 31 1072;al 11 11 7 3;lx 2 11 0;sx 0 11 0;sr 0 0 2;ai 6 0 2047;ci 6 4094;bc hi .Lqn;mz 1 0 0;mz 2 0 0;cz 0 .Lq3F;sb 6 0 63 63;eor-r 2 0 6;sr 2 2 6;clz 3 2;mz 11 64 0;sr 1 11 3;ar 2 0 6;lv 2 2 3;lsrv 2 2 3;l .Lq3F;mz 11 0 0;cz 7 .Lq3G;mz 11 256 0;l .Lq3G;ar 11 11 1;ldr-rw 0 12 11 1;ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 2 1 12;orr-r-lsl 2 2 11 16;sw 2 22 0;ai 22 22 4;mz 10 512 0;cz 7 .Lq3H;mz 10 768 0;l .Lq3H;ub 27 27 1 63;mz 13 0 0;cz 27 .Lq3I;l .Lq3J;rbit 8 27;clz 8 8;si 11 27 1;and-r 27 27 11;sr 9 8 13;ai 13 8 1;ai 11 31 514;al 11 11 8 1;ldr-h 14 11 0;sb 14 14 0 15;ai 6 14 1023;ci 6 2046;bc hi .Lqn;l .Lq3K;ci 9 16;bc lo .Lq3L;si 9 9 16;ai 11 10 240;ldr-rw 0 12 11 1;ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 31 11 16;sw 2 22 0;ai 22 22 4;b .Lq3K;l .Lq3L;sb 6 14 63 63;eor-r 2 14 6;sr 2 2 6;clz 3 2;mz 11 64 0;sr 1 11 3;ar 2 14 6;lv 2 2 3;lsrv 2 2 3;orr-r-lsl 11 1 9 4;ar 11 11 10;ldr-rw 0 12 11 1;ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 2 1 12;orr-r-lsl 2 2 11 16;sw 2 22 0;ai 22 22 4;nz 27 .Lq3J;l .Lq3I;ci 13 63;bc ge .Lqq;ldr-rw 0 12 10 1;ai 0 0 1;str-rw 0 12 10 1;orr-r-lsl 2 31 10 16;sw 2 22 0;ai 22 22 4",
        __th_1
    )

# Emit AArch64 NEON `flt 15 mode=0/1/4/5/11/12/13/14/15` fused JPEG fast & opt encoder with hoisted FDCT constants!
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
                                    xa_sba_s(
                                        "mr 19 1;mr 20 2;mr 21 3;sx 5 31 1024;ub 0 15 4 27;sx 0 31 1032;sx 4 31 1040;lw 22 19 0;ar 22 19 22;lw 23 19 4;ar 23 19 23;mz 0 0 0;ci 5 4;bc eq .Lq09;ci 5 5;bc eq .Lq09;ci 5 15;bc ne .Lq3M;l .Lq09;mz 0 1 0;si 23 23 1600;b .Lq3N;l .Lq3M;si 23 23 3072;l .Lq3N;sx 0 31 1048;ldur-x 24 19 12;lw 25 19 20;lw 0 19 28;si 0 0 2048;sx 0 31 1072;lw 0 19 32;si 0 0 2048;sx 0 31 1080;lw 0 19 36;si 0 0 2048;sx 0 31 1088;mz 26 0 0;l .Lq1A;lx 0 31 1040;cr 26 0;bc hs .LqY;cr 22 23;bc hi .LqY;lx 0 31 1024;ci 0 13;bc eq .Lq3w;ci 0 11;bc eq .Lq3O;ci 0 15;bc ne .Lqy;l .Lq3O",
                                        __th_4
                                    )
                            )(xa_r5a_idct8_load_k(__th_3))
                    )(xa_r5a_ldst_d8(sym("str-d"), 1200, 0, __th_2))
            )(xa_sba_s(
                    "l .Lqa;si 31 31 1280;sx 19 31 1120;sx 20 31 1128;sx 21 31 1136;sx 22 31 1144;sx 23 31 1152;sx 24 31 1160;sx 25 31 1168;sx 26 31 1176;sx 27 31 1184",
                    __th_1
                ))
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
                                                    xa_r5a_jenc_ld8x8_neon(__th_6)
                                            )(xa_sba_s(
                                                    "mz 0 0 0;sx 0 31 1056;l .Lq1z;lx 5 31 1024;lx 7 31 1056;cz 5 .Lq3P;ci 5 4;bc ne .Lq3Q;l .Lq3P;al 6 20 26 3;lx 8 31 1032;mz 0 0 0;sx 0 31 1064;b .Lqe;l .Lq3Q;ci 5 12;bc eq .Lq3R;ci 5 13;bc eq .Lq3S;ci 5 11;bc eq .Lq0a;ci 5 15;bc eq .Lq0a;lx 8 31 1032;ci 7 4;bc hs .Lq3T;ci 5 14;bc ne .Lq6e;ci 7 2;bc hs .Lqdm;l .Lq6e;al 6 20 26 4;ub 0 7 0 0;al 6 6 0 3;ci 7 2;bc lo .Lq3U;al 6 6 8 3;l .Lq3U;mz 0 0 0;sx 0 31 1064;b .Lqe;l .Lq3T;al 6 20 26 3;al 6 6 8 4;ci 7 4;bc eq .Lq3V;al 6 6 8 2;l .Lq3V;ub 8 8 1 63;si 0 7 3;sx 0 31 1064;b .Lqe;l .Lq3R;lx 8 31 1032;al 6 20 26 3;cz 7 .Lq0b;al 6 6 8 3;ci 7 1;bc eq .Lq0b;al 6 6 8 3;l .Lq0b;sx 7 31 1064;b .Lqe;l .Lq3S;ai 6 31 640;al 6 6 7 6;mz 8 8 0;sx 7 31 1064;b .Lqe;l .Lq0a;ci 7 4;bc hs .Lq3W;ai 6 31 640;ub 0 7 0 0;al 6 6 0 3;ci 7 2;bc lo .Lq3X;ai 6 6 128;l .Lq3X;mz 8 16 0;mz 0 0 0;sx 0 31 1064;b .Lqe;l .Lq3W;ai 6 31 896;ci 7 4;bc eq .Lq3Y;ai 6 6 64;l .Lq3Y;mz 8 8 0;si 0 7 3;sx 0 31 1064;l .Lqe",
                                                    __th_5
                                                ))
                                    )(xa_r5a_dup_s4(31, -2259, __th_4))
                            )(xa_r5a_dup_s4(30, 6437, __th_3))
                    )(xa_r5a_dup_s4(29, -11362, __th_2))
            )(xa_sba_s("l .Lqy", __th_1))
    )(xa_r5a_jenc_rgb8(xa_r5a_jenc_rgb16(a0)))
    a2 = xa_r5a_fdct_hoisted_onto(a1, ".Lq5T", 256, 0, None)
    a3 = xa_r5a_trn_quad(xa_r5a_trn_quad(xa_r5a_trn_quad(xa_r5a_trn_quad(a2, 0, 256), 16, 384), 128, 272), 144, 400)
    a4 = xa_r5a_fdct_hoisted_onto(a3, ".Lq5U", 256, 0, True)
    __th_1 = (lambda __th_1: xa_sba_s("lx 0 31 1048;nz 0 .Lq3D", __th_1))(xa_r5a_jenc_quant_neon(a4))
    __th_2 = xa_r5a_jenc_huff(__th_1)
    __th_3 = xa_sba_s("b .Lqq;l .Lqdm;ai 6 21 1792;lw 0 6 0;lw 1 6 4;mr 15 0", __th_2)
    __th_4 = xa_r5a_jenc_put64(".Lq6c", __th_3)
    __th_5 = xa_sba_s("add-i12 6 21 3;ai 6 6 2048;lw 0 6 0;lw 1 6 4;mr 15 0", __th_4)
    __th_6 = xa_r5a_jenc_put64(".Lq6d", __th_5)
    __th_7 = xa_sba_s("b .Lqq", __th_6)
    __th_8 = xa_r5a_jenc_tok(__th_7)
    return xa_r5a_jenc_row_epilogue(__th_8)

# Emit AArch64 NEON 16-pixel NV12/NV21 chroma load (`ld2 {v4.8b,v5.8b}, [x3], #16`) + 2x replicate -> v4..v7 (u16), Y -> v0..v1.
# local
def xa_r5a_nv12_ld(pfx, acc):
    lsw = (pfx + "_sw")
    ldn = (pfx + "_dn")
    __th_1 = acc
    __th_2 = xa_sba_s("ru 215973988", __th_1)
    __th_3 = cons([sym("tbnz"), 7, 1, lsw], __th_2)
    __th_4 = xa_sba_s("ru 1308899460;ru 1308965030", __th_3)
    __th_5 = cons([sym("b"), ldn], __th_4)
    __th_6 = cons([sym("lbl"), lsw], __th_5)
    __th_7 = xa_sba_s("ru 1308899462;ru 1308965028", __th_6)
    __th_8 = cons([sym("lbl"), ldn], __th_7)
    return xa_sba_s("q5 5 4;q1 4 4;q5 7 6;q1 6 6;q7 0 2;q5 1 0;q1 0 0", __th_8)

# Emit AArch64 NEON `flt 10 bpp=13` 16-pixel semi-planar NV12/NV21 -> RGBA32 (`ld2` + `st4.16b`, 64B/iter).
# Entry: x1=dp, x2=yp, x3=uvp, x4=w, x15=subm (0=NV12 studio, 1=NV12 full, 2=NV21 studio, 3=NV21 full).
# local
def xa_r5a_nv12_onto(acc):
    __th_1 = acc
    __th_2 = xa_sba_s(
        "l .Lq2I;ub 6 4 4 63;ub 6 6 60 59;cz 6 .Lq2;ub 7 15 0 3;mr 12 6;ru 1325918195;tbnz 7 0 .Lq0c",
        __th_1
    )
    __th_3 = xa_r5a_dup_s4_full(20, 19077, __th_2)
    __th_4 = xa_r5a_dup_s4_full(21, 26149, __th_3)
    __th_5 = xa_r5a_dup_s4_full(22, 6419, __th_4)
    __th_6 = xa_r5a_dup_s4_full(23, 13320, __th_5)
    __th_7 = xa_r5a_dup_s4_full(24, 33050, __th_6)
    __th_8 = xa_r5a_dup_s4_full(25, -14234, __th_7)
    __th_9 = xa_r5a_dup_s4_full(26, 8708, __th_8)
    __th_10 = xa_sba_s("l .Lq3Z", __th_9)
    __th_11 = xa_r5a_nv12_ld(".Lq5V", __th_10)
    __th_12 = xa_r5a_dup_s4_full(18, -17685, __th_11)
    __th_13 = xa_r5a_vp8_yuv8(0, 4, 6, __th_12)
    __th_14 = xa_sba_s("v-mov 0 28;v-mov 4 29;v-mov 6 30", __th_13)
    __th_15 = xa_r5a_vp8_yuv8(1, 5, 7, __th_14)
    __th_16 = xa_sba_s(
        "q2 16 0;q2 17 4;q2 18 6;q6 16 28;q6 17 29;q6 18 30;ru 1285488688;si 12 12 16;nz 12 .Lq3Z;mr 0 6;b .Lq9;l .Lq0c",
        __th_15
    )
    __th_17 = xa_r5a_hoist_jpeg_ycc(__th_16)
    __th_18 = xa_sba_s("mz 14 128 0;q3 26 14;l .Lq40", __th_17)
    __th_19 = xa_r5a_nv12_ld(".Lq0c", __th_18)
    __th_20 = xa_sba_s("v-sub h8 4 4 26;v-sub h8 5 5 26;v-sub h8 6 6 26;v-sub h8 7 7 26", __th_19)
    __th_21 = xa_r5a_jpeg_ycc8(0, 4, 6, __th_20)
    __th_22 = xa_sba_s("q2 16 28;q2 17 29;q2 18 30", __th_21)
    __th_23 = xa_r5a_jpeg_ycc8(1, 5, 7, __th_22)
    return xa_sba_s("q6 16 28;q6 17 29;q6 18 30;ru 1285488688;si 12 12 16;nz 12 .Lq40;mr 0 6;b .Lq9", __th_23)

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
                                                        xa_sba_s("l .Lq2;mz 0 0 0;l .Lq9;sx 31 28 224;ret", __th_6)
                                                )(xa_r5a_nv12_onto(__th_5))
                                        )(xa_r5a_color_onto(__th_4))
                                )(xa_r5a_color_rgb420_onto(__th_3))
                        )(xa_r5a_color_row_onto(__th_2))
                )(xa_sba_s("ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3", __th_1))
        )([[sym("lbl"), lbl]])
    )

# Emit AArch64 NEON `flt 19 mode=2` (bpp=8 on rt_r5_jdec_hw) 8x8 Progressive Strip IDCT with NEON dequant + 15-diag zigzag + shared hoisted-s4 IDCT!
# local
def xa_r5a_jprog_idct_onto(acc):
    __th_1 = acc
    __th_2 = xa_sba_s("l .Lq41;si 31 31 704", __th_1)
    __th_3 = xa_r5a_ldst_x19(sym("str-x"), 512, 0, __th_2)
    __th_4 = xa_r5a_ldst_d8(sym("str-d"), 592, 0, __th_3)
    __th_5 = xa_sba_s(
        "mr 19 1;mr 20 2;mr 21 3;mr 22 15;mr 23 4;ub 24 15 61 60;v-movi0 0;sq 0 31 112;sq 0 31 256",
        __th_4
    )
    __th_6 = xa_r5a_idct8_load_h8(__th_5)
    __th_7 = xa_sba_s(
        "mz 25 0 0;l .Lq42;cr 25 23;bc hs .Lq43;mz 26 0 0;l .Lq44;cr 26 22;bc hs .Lq45;mul 6 25 22;ar 6 6 26;al 6 20 6 7;ub 0 25 61 60;mul 27 0 24;al 27 27 26 3;ar 27 27 19",
        __th_6
    )
    __th_8 = xa_r5a_ldq8(16, 6, 0, 0, __th_7)
    __th_9 = xa_sba_s(
        "p6 0 17 18;p6 1 19 20;p6 2 21 22;p6 0 0 1;p6 2 2 23;p6 0 0 2;qe 0 0;r2 1310211072 1 0;or 0 0 1;qe 1 16;ub 1 1 16 63;or 0 0 1;r2 1310211072 1 16;or 0 0 1;nz 0 .Lq46;ldr-h 0 6 0;sb 0 0 0 15;ldr-h 1 21 0;sb 1 1 0 15;mul 0 0 1;ai 0 0 4;sb 0 0 3 63;ai 0 0 128;ci 0 0;bc ge .Lq47;mz 0 0 0;l .Lq47;ci 0 255;bc le .Lq48;mz 0 255 0;l .Lq48;q8 0 0;mr 1 27;mz 2 8 0;l .Lq49;str-d 0 1 0;ar 1 1 24;si 2 2 1;nz 2 .Lq49;b .Lq4a;l .Lq46;lq 0 21 0;lq 1 21 16;lq 2 21 32;lq 3 21 48;p1 16 16 0;p1 17 17 1;p1 18 18 2;p1 19 19 3;sq 16 31 128;sq 17 31 144;sq 18 31 160;sq 19 31 176;lq 0 21 64;lq 1 21 80;lq 2 21 96;lq 3 21 112;p1 20 20 0;p1 21 21 1;p1 22 22 2;p1 23 23 3;sq 20 31 192;sq 21 31 208;sq 22 31 224;sq 23 31 240",
        __th_8
    )
    __th_10 = xa_r5a_izz16_load(128, 256, __th_9)
    __th_11 = xa_sba_s(
        "mr 0 27;mr 1 24;ai 2 31 256;bl .Lqw;l .Lq4a;ai 26 26 1;b .Lq44;l .Lq45;ai 25 25 1;b .Lq42;l .Lq43",
        __th_10
    )
    __th_12 = xa_r5a_ldst_x19(sym("ldr-x"), 512, 0, __th_11)
    __th_13 = xa_r5a_ldst_d8(sym("ldr-d"), 592, 0, __th_12)
    return xa_sba_s("ai 31 31 704;mz 0 1 0;b .Lqj", __th_13)

# Emit 8-chunk wrap-free NEON s16*s16 -> s32 range check (`-1024 <= c*q <= 1023`, v8..v23=q_s32[0..15], v24=1024, v25=-2048, v26=fail_or).
# local
def xa_r5a_jps_chk8(k, acc):
    if (k >= 8):
        return acc
    else:
        ql = (8 + (k * 2))
        qh = (9 + (k * 2))
        return xa_r5a_jps_chk8((k + 1), (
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
                                                        xa_sba_s("a 27 27 24;n 27 27 25;o 26 26 27", __th_6)
                                                )(cons([sym("v-mul"), sym("s4"), 27, 27, qh], __th_5))
                                        )(cons(xa_r4a_r2(1326490624, 27, k), __th_4))
                                )(xa_sba_s("a 27 27 24;n 27 27 25;o 26 26 27", __th_3))
                        )(cons([sym("v-mul"), sym("s4"), 27, 27, ql], __th_2))
                )(cons(xa_r4a_r2(252748800, 27, k), __th_1))
        )(acc))

# Hoist all 64 s16 quant entries from [x3] widened into s32 vectors v8..v23 (16 vectors, zero per-block q widen!).
# local
def xa_r5a_jps_ldq(k, acc):
    if (k >= 8):
        return acc
    else:
        return xa_r5a_jps_ldq((k + 1), cons(
            xa_r4a_r2(1326490624, (9 + (k * 2)), 0),
            cons(xa_r4a_r2(252748800, (8 + (k * 2)), 0), cons([sym("ldr-q"), 0, 3, (k * 16)], acc))
        ))

# Emit AArch64 NEON `flt 19 mode=5` (bpp=10 on rt_r5_jdec_hw) wrap-free progressive dequant range checker!
# local
def xa_r5a_jprog_safe_onto(acc):
    __th_1 = acc
    __th_2 = xa_sba_s("l .Lq4b;si 31 31 64", __th_1)
    __th_3 = xa_r5a_ldst_d8(sym("str-d"), 0, 0, __th_2)
    __th_4 = xa_r5a_jps_ldq(0, __th_3)
    __th_5 = xa_r5a_dup_s4(24, 1024, __th_4)
    __th_6 = xa_r5a_dup_s4(25, -2048, __th_5)
    __th_7 = xa_sba_s("v-movi0 26;l .Lq4c;cz 4 .Lq4d", __th_6)
    __th_8 = xa_r5a_ldq8(0, 2, 0, 0, __th_7)
    __th_9 = xa_sba_s(
        "o 27 1 2;o 28 3 4;o 29 5 6;o 27 27 28;o 29 29 7;o 27 27 29;qe 0 27;r2 1310211072 6 27;or 0 0 6;qe 6 0;ub 6 6 16 63;or 0 0 6;r2 1310211072 6 0;or 0 0 6;cz 0 .Lq4e",
        __th_8
    )
    __th_10 = xa_r5a_jps_chk8(0, __th_9)
    __th_11 = xa_sba_s(
        "l .Lq4e;ai 2 2 128;si 4 4 1;b .Lq4c;l .Lq4d;qe 0 26;r2 1310211072 6 26;or 0 0 6;mz 7 1 0;cz 0 .Lq4f;mz 7 2 0;l .Lq4f;str-b 7 1 0",
        __th_10
    )
    __th_12 = xa_r5a_ldst_d8(sym("ldr-d"), 0, 0, __th_11)
    return xa_sba_s("ai 31 31 64;mz 0 1 0;b .Lqj", __th_12)

# Emit inline Progressive AC Huffman decode from x20=pp (10-bit fast + 1..16-bit slow) -> x0=sym, else jump `rb`.
# local
def xa_r5a_jp_achuff(pfx, rb, acc):
    lsl = (pfx + "_sl")
    llp = (pfx + "_lp")
    lnx = (pfx + "_nx")
    lgot = (pfx + "_gt")
    __th_1 = xa_r5a_jdec_refill_ex((pfx + "_r"), -1, acc)
    __th_2 = xa_sba_s("ci 25 10", __th_1)
    __th_3 = cons([sym("bcond"), "lo", lsl], __th_2)
    __th_4 = xa_sba_s("ub 0 24 54 63;ldr-rw 0 20 0 1", __th_3)
    __th_5 = cons([sym("cbz"), 0, lsl], __th_4)
    __th_6 = xa_sba_s("ub 1 0 0 4;cr 1 25", __th_5)
    __th_7 = cons([sym("bcond"), "hi", rb], __th_6)
    __th_8 = xa_sba_s("lv 24 24 1;sr 25 25 1;ub 0 0 6 31", __th_7)
    __th_9 = cons([sym("b"), lgot], __th_8)
    __th_10 = cons([sym("lbl"), lsl], __th_9)
    __th_11 = xa_sba_s("add-i12 11 20 1;mz 6 1 0", __th_10)
    __th_12 = cons([sym("lbl"), llp], __th_11)
    __th_13 = xa_sba_s("ci 6 16", __th_12)
    __th_14 = cons([sym("bcond"), "hi", rb], __th_13)
    __th_15 = xa_sba_s("cr 6 25", __th_14)
    __th_16 = cons([sym("bcond"), "hi", rb], __th_15)
    __th_17 = xa_sba_s("si 2 6 1;al 2 11 2 2;lw 9 2 0;sb 9 9 0 31;mz 1 64 0;sr 1 1 6;lsrv 0 24 1;cr 0 9", __th_16)
    __th_18 = cons([sym("bcond"), "ge", lnx], __th_17)
    __th_19 = xa_sba_s("lv 24 24 6;sr 25 25 6;lw 9 2 64;sb 9 9 0 31;ar 0 0 9;ci 0 0", __th_18)
    __th_20 = cons([sym("bcond"), "lt", rb], __th_19)
    __th_21 = xa_sba_s("ci 0 255", __th_20)
    __th_22 = cons([sym("bcond"), "hi", rb], __th_21)
    __th_23 = xa_sba_s("ar 0 11 0;lb 0 0 128", __th_22)
    __th_24 = cons([sym("b"), lgot], __th_23)
    __th_25 = cons([sym("lbl"), lnx], __th_24)
    __th_26 = xa_sba_s("ai 6 6 1", __th_25)
    __th_27 = cons([sym("b"), llp], __th_26)
    return cons([sym("lbl"), lgot], __th_27)

# Emit fast 1-bit refill for Progressive AC Refine (98.5% skipped via single `cbnz x25`).
# local
def xa_r5a_jp_refill1(pfx, acc):
    lok = (pfx + "_1ok")
    __th_1 = acc
    __th_2 = cons([sym("cbnz"), 25, lok], __th_1)
    __th_3 = xa_r5a_jdec_refill_ex((pfx + "_1r"), -1, __th_2)
    return cons([sym("lbl"), lok], __th_3)

# Emit Progressive AC First (mode=0) block body: x19=bptr, x26=eb, x27=se, x16=k, [sp+248]=ss, [sp+256]=al.
# local
def xa_r5a_jprog_ac_first_onto(acc):
    __th_1 = xa_sba_s(
        "l .Lq4g;cz 26 .Lq4h;si 26 26 1;b .Lqf;l .Lq4h;lx 16 31 248;l .Lq0d;cr 16 27;bc gt .Lqf",
        acc
    )
    __th_2 = xa_r5a_jp_achuff(".Lq5W", ".Lq7", __th_1)
    __th_3 = xa_sba_s(
        "ub 9 0 0 3;ub 0 0 4 7;nz 9 .Lq4i;ci 0 15;bc ne .Lq4j;ai 16 16 16;ai 6 27 1;cr 16 6;bc gt .Lq7;b .Lq0d;l .Lq4j;cz 0 .Lqf;mr 9 0;cr 9 25;bc ls .Lq4k",
        __th_2
    )
    __th_4 = xa_r5a_jdec_refill_ex(".Lq5X", -1, __th_3)
    return xa_sba_s(
        "cr 9 25;bc hi .Lq7;l .Lq4k;mz 1 64 0;sr 1 1 9;lsrv 6 24 1;lv 24 24 9;sr 25 25 9;mz 26 1 0;lv 26 26 9;ar 26 26 6;si 26 26 1;b .Lqf;l .Lq4i;ci 9 10;bc hi .Lq7;ar 16 16 0;cr 16 27;bc gt .Lq7;cr 9 25;bc hi .Lq7;mz 1 64 0;sr 1 1 9;lsrv 0 24 1;ci 24 0;bc lt .Lq4l;r3 2854223872 2 31 24;lsrv 2 2 1;sr 0 31 2;l .Lq4l;lv 24 24 9;sr 25 25 9;lx 1 31 256;lv 0 0 1;al 11 19 16 1;str-h 0 11 0;ai 16 16 1;b .Lq0d",
        __th_4
    )

# Emit Progressive AC Refine (mode=1) block body: NEON all-zero AC skip on eb>0 + lazy 128B snapshot at [sp+0..127] for exact rollback!
# local
def xa_r5a_jprog_ac_ref_onto(acc):
    __th_1 = acc
    __th_2 = xa_sba_s("l .Lq4m;lx 16 31 248;nz 26 .Lq4n", __th_1)
    __th_3 = xa_r5a_ldq8(0, 19, 0, 0, __th_2)
    __th_4 = xa_r5a_stq8(0, 31, 0, 0, __th_3)
    __th_5 = xa_sba_s("mz 6 1 0;sx 6 31 352;l .Lq4o;cr 16 27;bc gt .Lqf", __th_4)
    __th_6 = xa_r5a_jp_achuff(".Lq5Y", ".Lqb", __th_5)
    __th_7 = xa_sba_s(
        "ub 9 0 0 3;ub 0 0 4 7;ci 9 1;bc hi .Lqb;cz 9 .Lq4p;cz 25 .Lqb;mr 11 14;ci 24 0;bc lt .Lq4q;mr 11 15;l .Lq4q;sx 11 31 344;ar 24 24 24;si 25 25 1;mr 9 0;mz 10 1 0;b .Lqo;l .Lq4p;ci 0 15;bc ne .Lq4r;mz 9 15 0;mz 10 0 0;b .Lqo;l .Lq4r;nz 0 .Lq4s;mz 26 1 0;b .Lqz;l .Lq4s;mr 9 0;cr 9 25;bc ls .Lq4t",
        __th_6
    )
    __th_8 = xa_r5a_jdec_refill_ex(".Lq5Z", -1, __th_7)
    __th_9 = xa_sba_s(
        "cr 9 25;bc hi .Lqb;l .Lq4t;mz 1 64 0;sr 1 1 9;lsrv 6 24 1;lv 24 24 9;sr 25 25 9;mz 26 1 0;lv 26 26 9;ar 26 26 6;b .Lqz;l .Lqo;cr 16 27;bc gt .Lqb;al 11 19 16 1;ldr-h 0 11 0;cz 0 .Lq4u",
        __th_8
    )
    __th_10 = xa_r5a_jp_refill1(".Lq60", __th_9)
    __th_11 = xa_sba_s(
        "cz 25 .Lqb;ub 6 24 63 63;ar 24 24 24;si 25 25 1;cz 6 .Lq4v;al 11 19 16 1;ldr-h 0 11 0;sb 0 0 0 15;mr 2 14;ci 0 0;bc ge .Lq4w;mr 2 15;l .Lq4w;ar 0 0 2;str-h 0 11 0;l .Lq4v;ai 16 16 1;b .Lqo;l .Lq4u;cz 9 .Lq4x;si 9 9 1;ai 16 16 1;b .Lqo;l .Lq4x;cz 10 .Lq4y;lx 0 31 344;str-h 0 11 0;l .Lq4y;ai 16 16 1;b .Lq4o;l .Lq4n",
        __th_10
    )
    __th_12 = xa_r5a_ldq8(0, 19, 0, 0, __th_11)
    __th_13 = xa_sba_s(
        "o 16 1 2;o 17 3 4;o 18 5 6;o 16 16 17;o 18 18 7;o 16 16 18;qe 0 16;r2 1310211072 6 16;or 0 0 6;qe 6 0;ub 6 6 16 63;or 0 0 6;r2 1310211072 6 0;or 0 0 6;cz 0 .Lq0e",
        __th_12
    )
    __th_14 = xa_r5a_stq8(0, 31, 0, 0, __th_13)
    __th_15 = xa_sba_s(
        "mz 6 1 0;sx 6 31 352;l .Lqz;cr 16 27;bc gt .Lq0e;al 11 19 16 1;ldr-h 0 11 0;cz 0 .Lq0f",
        __th_14
    )
    __th_16 = xa_r5a_jp_refill1(".Lq61", __th_15)
    __th_17 = xa_sba_s(
        "cz 25 .Lqb;ub 6 24 63 63;ar 24 24 24;si 25 25 1;cz 6 .Lq0f;al 11 19 16 1;ldr-h 0 11 0;sb 0 0 0 15;mr 2 14;ci 0 0;bc ge .Lq4z;mr 2 15;l .Lq4z;ar 0 0 2;str-h 0 11 0;l .Lq0f;ai 16 16 1;b .Lqz;l .Lq0e;si 26 26 1;b .Lqf;l .Lqb;lx 6 31 352;cz 6 .Lq7",
        __th_16
    )
    __th_18 = xa_r5a_ldq8(0, 31, 0, 0, __th_17)
    __th_19 = xa_r5a_stq8(0, 19, 0, 0, __th_18)
    return xa_sba_s("b .Lq7", __th_19)

# Emit AArch64 `flt 19 mode=0/1` (bpp=6/7 on rt_r5_jdec_hw) Progressive AC First / AC Refine leaf!
# local
def xa_r5a_jprog_ac_onto(acc):
    __th_1 = acc
    __th_2 = xa_sba_s("l .Lq0g;si 31 31 384", __th_1)
    __th_3 = xa_r5a_ldst_x19(sym("str-x"), 128, 0, __th_2)
    __th_4 = xa_sba_s(
        "sx 1 31 208;sx 2 31 216;mr 20 3;si 0 5 6;sx 0 31 232;ar 21 2 15;si 23 21 4;ar 8 1 4;sx 8 31 224;lx 22 8 0;ar 22 2 22;lx 24 8 8;lx 25 8 16;nz 25 .Lq4A;mz 24 0 0;b .Lq4B;l .Lq4A;mz 1 64 0;sr 1 1 25;lv 24 24 1;l .Lq4B;lx 0 8 24;sx 0 31 280;lx 1 8 32;sx 1 31 240;lx 26 8 40;lx 6 8 48;ub 7 6 0 5;sx 7 31 248;ub 27 6 8 13;ub 1 6 16 19;sx 1 31 256;mz 14 1 0;lv 14 14 1;sr 15 31 14;ub 7 6 24 39;sx 7 31 264;ub 7 6 40 55;sx 7 31 272;udiv 1 0 7;sx 1 31 296;mul 2 1 7;sr 2 0 2;sx 2 31 288",
        __th_3
    )
    __th_5 = xa_r5a_hoist_swar_ff(__th_4)
    __th_6 = xa_sba_s(
        "l .Lq4C;lx 0 31 280;lx 1 31 240;cr 0 1;bc hs .Lq4D;sx 22 31 304;sx 24 31 312;sx 25 31 320;sx 26 31 328;sx 31 31 352;lx 0 31 296;lx 1 31 264;mul 19 0 1;lx 0 31 288;ar 19 19 0;lx 0 31 208;al 19 0 19 7;lx 0 31 232;cz 0 .Lq4g;b .Lq4m",
        __th_5
    )
    __th_7 = xa_r5a_jprog_ac_first_onto(__th_6)
    __th_8 = xa_r5a_jprog_ac_ref_onto(__th_7)
    __th_9 = xa_sba_s(
        "l .Lqf;lx 0 31 280;ai 0 0 1;sx 0 31 280;lx 0 31 288;ai 0 0 1;lx 1 31 272;cr 0 1;bc lo .Lq4E;mz 0 0 0;lx 1 31 296;ai 1 1 1;sx 1 31 296;l .Lq4E;sx 0 31 288;b .Lq4C;l .Lq7;lx 22 31 304;lx 24 31 312;lx 25 31 320;lx 26 31 328;mz 7 2 0;b .Lq4F;l .Lq4D;mz 7 1 0;l .Lq4F;nz 25 .Lq4G;mz 24 0 0;b .Lq4H;l .Lq4G;mz 1 64 0;sr 1 1 25;lsrv 24 24 1;l .Lq4H;lx 8 31 224;lx 2 31 216;sr 22 22 2;sx 22 8 0;sx 24 8 8;sx 25 8 16;lx 0 31 280;sx 0 8 24;sx 26 8 40;sx 7 8 56",
        __th_8
    )
    __th_10 = xa_r5a_ldst_x19(sym("ldr-x"), 128, 0, __th_9)
    return xa_sba_s("ai 31 31 384;mz 0 1 0;b .Lqj", __th_10)

# Emit Progressive DC Refine (ah>0) MCU body for `.Lq0h` (6 raw bits -> 4 Y + Cb + Cr s16 slots).
# local
def xa_r5a_jprog_dc_ref_onto(acc):
    __th_1 = xa_r5a_jdec_refill_ex(".Lq62", -1, xa_sba_s("l .Lq4I", acc))
    return xa_sba_s(
        "ci 25 6;bc lo .Lq8;ub 8 24 58 63;mz 1 6 0;lv 24 24 1;si 25 25 6;lx 1 31 96;mz 9 1 0;lv 9 9 1;lx 11 31 120;ar 6 26 26;mul 6 6 11;ar 6 6 27;ar 6 6 27;al 6 19 6 1;ar 11 11 11;mz 0 0 0;tbz 8 5 .Lq4J;mr 0 9;l .Lq4J;str-h 0 6 0;mz 0 0 0;tbz 8 4 .Lq4K;mr 0 9;l .Lq4K;str-h 0 6 2;ar 6 6 11;mz 0 0 0;tbz 8 3 .Lq4L;mr 0 9;l .Lq4L;str-h 0 6 0;mz 0 0 0;tbz 8 2 .Lq4M;mr 0 9;l .Lq4M;str-h 0 6 2;lx 11 31 128;mul 6 26 11;ar 6 6 27;ar 6 6 6;lx 7 31 136;ar 7 7 6;ar 7 7 19;mz 0 0 0;tbz 8 1 .Lq4N;mr 0 9;l .Lq4N;str-h 0 7 0;lx 7 31 144;ar 7 7 6;ar 7 7 19;mz 0 0 0;tbz 8 0 .Lq4O;mr 0 9;l .Lq4O;str-h 0 7 0;b .Lq0i",
        __th_1
    )

# Emit AArch64 `flt 19 mode=3` (bpp=9 on rt_r5_jdec_hw) Progressive 4:2:0 Interleaved DC First/Refine leaf!
# local
def xa_r5a_jprog_dc_onto(acc):
    __th_1 = acc
    __th_2 = xa_sba_s("l .Lq0h;si 31 31 224", __th_1)
    __th_3 = xa_r5a_ldst_x19(sym("str-x"), 0, 0, __th_2)
    __th_4 = xa_sba_s(
        "mr 19 1;mr 20 2;mr 14 3;ar 8 1 4;sx 8 31 80;lx 22 8 0;ar 22 2 22;lx 0 8 8;sx 0 31 88;lx 0 8 16;sx 0 31 96;lx 6 8 24;ub 0 6 0 15;sx 0 31 104;ub 0 6 16 31;sx 0 31 112;ub 0 6 32 47;sx 0 31 120;ub 0 6 48 63;sx 0 31 128;lx 0 8 32;sx 0 31 136;lx 0 8 40;sx 0 31 144;lx 0 8 48;sx 0 31 152;lx 21 8 56;ar 21 2 21;si 23 21 4;mz 24 0 0;mz 25 0 0;sx 24 31 160;sx 24 31 168;sx 24 31 176",
        __th_3
    )
    __th_5 = xa_r5a_hoist_swar_ff(__th_4)
    __th_6 = xa_sba_s(
        "mz 26 0 0;l .Lq4P;lx 0 31 112;cr 26 0;bc hs .Lq4Q;mz 27 0 0;l .Lq4R;lx 0 31 104;cr 27 0;bc hs .Lq4S;lx 0 31 88;nz 0 .Lq4I;mz 16 0 0;l .Lq4T;ci 16 6;bc hs .Lq0i;mz 17 0 0;ci 16 4;bc lo .Lq4U;si 17 16 3;l .Lq4U;lx 7 31 152;ub 1 17 61 60;lsrv 7 7 1;ub 7 7 0 0",
        __th_5
    )
    __th_7 = xa_r5a_jdec_refill_ex(".Lq63", -1, __th_6)
    __th_8 = xa_sba_s(
        "ci 25 10;bc lo .Lq0j;ub 0 24 54 63;al 11 14 7 12;ldr-rw 0 11 0 1;cz 0 .Lq0j;ub 1 0 0 4;cr 1 25;bc hi .Lq8;lv 24 24 1;sr 25 25 1;ub 6 0 5 5;cz 6 .Lq4V;ub 0 0 10 31;si 0 0 2048;b .Lq0k;l .Lq0j;add-i12 11 14 2;al 11 11 7 9;mz 6 1 0;l .Lq4W;ci 6 16;bc hi .Lq8;cr 6 25;bc hi .Lq8;si 2 6 1;al 2 11 2 2;lw 9 2 0;sb 9 9 0 31;mz 1 64 0;sr 1 1 6;lsrv 0 24 1;cr 0 9;bc ge .Lq4X;lv 24 24 6;sr 25 25 6;lw 9 2 64;sb 9 9 0 31;ar 0 0 9;ci 0 0;bc lt .Lq8;ci 0 255;bc hi .Lq8;ar 0 11 0;lb 0 0 128;b .Lq4Y;l .Lq4X;ai 6 6 1;b .Lq4W;l .Lq4V;ub 0 0 6 31;l .Lq4Y;ci 0 11;bc hi .Lq8;cz 0 .Lq0k;mr 9 0",
        __th_7
    )
    __th_9 = xa_r5a_jdec_refill_ex(".Lq64", -1, __th_8)
    __th_10 = xa_sba_s(
        "cr 9 25;bc hi .Lq8;mz 1 64 0;sr 1 1 9;lsrv 0 24 1;ci 24 0;bc lt .Lq4Z;r3 2854223872 2 31 24;lsrv 2 2 1;sr 0 31 2;l .Lq4Z;lv 24 24 9;sr 25 25 9;l .Lq0k;ai 11 31 160;al 11 11 17 3;lx 2 11 0;ar 0 0 2;sx 0 11 0;lx 1 31 96;lv 0 0 1;ci 16 4;bc hs .Lq50;ar 6 26 26;ub 1 16 1 1;ar 6 6 1;lx 11 31 120;mul 6 6 11;ar 2 27 27;ub 1 16 0 0;ar 6 6 2;ar 6 6 1;al 6 19 6 1;str-h 0 6 0;b .Lq51;l .Lq50;lx 11 31 128;mul 6 26 11;ar 6 6 27;ar 6 6 6;lx 11 31 136;ci 16 4;bc eq .Lq52;lx 11 31 144;l .Lq52;ar 6 6 11;ar 6 6 19;str-h 0 6 0;l .Lq51;ai 16 16 1;b .Lq4T",
        __th_9
    )
    __th_11 = xa_r5a_jprog_dc_ref_onto(__th_10)
    __th_12 = xa_sba_s(
        "l .Lq0i;ai 27 27 1;b .Lq4R;l .Lq4S;ai 26 26 1;b .Lq4P;l .Lq8;mz 7 2 0;b .Lq53;l .Lq4Q;mz 7 1 0;l .Lq53;lx 8 31 80;sr 22 22 20;ub 0 25 3 63;sr 22 22 0;sx 22 8 0;sx 7 8 56",
        __th_11
    )
    __th_13 = xa_r5a_ldst_x19(sym("ldr-x"), 0, 0, __th_12)
    return xa_sba_s("ai 31 31 224;mz 0 1 0;b .Lqj", __th_13)

# Top-level AArch64 NEON fused JPEG decoder leaf (`rt_r5_jdec_hw`: flt 16 modes 0..9 & flt 19 bpp=6/7/8/9/10).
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
                                                                        (lambda __th_9: xa_r5a_jdec_slow_refill_onto(__th_9))(xa_r5a_idct8_inreg_onto(__th_8))
                                                                )(xa_sba_s("l .Lq54;mz 0 0 0;l .Lqj;sx 31 28 224;ret", __th_7))
                                                        )(xa_r5a_jprog_safe_onto(__th_6))
                                                )(xa_r5a_jprog_dc_onto(__th_5))
                                        )(xa_r5a_jprog_ac_onto(__th_4))
                                )(xa_r5a_jprog_idct_onto(__th_3))
                        )(xa_r5a_jdec_row_onto(__th_2))
                )(xa_sba_s(
                        "ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 5 6;bc eq .Lq0g;ci 5 7;bc eq .Lq0g;ci 5 8;bc eq .Lq41;ci 5 9;bc eq .Lq0h;ci 5 10;bc eq .Lq4b;ci 5 2;bc ne .Lq54",
                        __th_1
                    ))
        )([[sym("lbl"), lbl]])
    )

# Emit AArch64 pure-GPR SWAR `flt 14` JPEG token bitstream emitter (x1=dp, x2=toks, x3=htab, x4=cnt).
# local
def xa_r5a_jenc_emit_onto(acc):
    __th_1 = acc
    return xa_sba_s(
        "l .Lq55;nz 5 .LqA;lw 5 1 0;ar 5 1 5;lw 8 1 4;si 8 8 16;ar 8 1 8;ldur-x 12 1 12;lw 13 1 20;mz 9 0 0;mz 14 257 0;movk 14 257 1;mz 15 32896 0;movk 15 32896 1;l .Lq56;cr 9 4;bc hs .Lqg;cr 5 8;bc hi .Lqg;ldr-rw 7 2 9 1;ub 6 7 26 31;nz 6 .Lqg;ub 11 7 16 25;ldr-rw 0 3 11 1;ub 6 0 16 31;ub 0 0 0 15;ub 11 7 12 15;ar 10 6 11;ci 10 32;bc hi .Lqg;lv 0 0 11;ub 7 7 0 11;or 0 0 7;lv 12 12 10;or 12 12 0;ar 13 13 10;ci 13 32;bc lo .Lq0l;si 13 13 32;lsrv 0 12 13;ub 0 0 0 31;mvn-r 6 0;sr 6 6 14;and-r 6 6 0;and-r 6 6 15;nz 6 .Lq57;rev32 0 0;sw 0 5 0;ai 5 5 4;b .Lq0l;l .Lq57;rev32 0 0;mz 6 4 0;l .Lq58;ub 7 0 0 7;str-b 7 5 0;ai 5 5 1;ci 7 255;bc ne .Lq59;str-b 31 5 0;ai 5 5 1;l .Lq59;ub 0 0 8 63;si 6 6 1;nz 6 .Lq58;l .Lq0l;ai 9 9 1;b .Lq56;l .Lqg;ci 13 8;bc lo .Lq5a;si 13 13 8;lsrv 6 12 13;ub 6 6 0 7;str-b 6 5 0;ai 5 5 1;ci 6 255;bc ne .Lqg;str-b 31 5 0;ai 5 5 1;b .Lqg;l .Lq5a;mz 6 1 0;lv 6 6 13;si 6 6 1;and-r 12 12 6;sr 5 5 1;sw 5 1 0;stur-x 12 1 12;sw 13 1 20;sw 9 1 56;mz 0 1 0;b .Lq00",
        __th_1
    )

# Top-level AArch64 NEON fused JPEG encoder leaf (`rt_r5_jenc_hw`: flt 14 SWAR emit & flt 15 modes 0/1/4/5/11/12/13/15).
# local
def xa_r5a_jenc_ir(lbl):
    return reverse(
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        xa_sba_s("l .LqA;mz 0 0 0;l .Lq00;sx 31 28 224;ret", __th_4)
                                )(xa_r5a_jenc_emit_onto(__th_3))
                        )(xa_r5a_jenc_row_onto(__th_2))
                )(xa_sba_s(
                        "ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 0 14;bc eq .Lq55;ci 0 15;bc ne .LqA;ci 5 0;bc eq .Lqa;ci 5 1;bc eq .Lqa;ci 5 4;bc eq .Lqa;ci 5 5;bc eq .Lqa;ci 5 11;bc eq .Lqa;ci 5 12;bc eq .Lqa;ci 5 13;bc eq .Lqa;ci 5 14;bc eq .Lqa;ci 5 15;bc ne .LqA",
                        __th_1
                    ))
        )([[sym("lbl"), lbl]])
    )

# --- Hand-assembled AArch64 ARMv8.0 NEON SIMD Batch Leaf (`rt_simd_batch_hw`) ---
# Materialize 32-bit unsigned constant `v` into AArch64 GPR `r`.
# local
def xa_sba_li32(r, v, acc):
    lo = (v & 65535)
    hi = ((v >> 16) & 65535)
    if al_num_eq(hi, 0):
        return cons([sym("movz"), r, lo, 0], acc)
    else:
        return cons([sym("movk"), r, hi, 1], cons([sym("movz"), r, lo, 0], acc))

# Broadcast 32-bit constant `v` into NEON `s4` vector register `vd` via `x14`.
# local
def xa_sba_dup(vd, v, acc):
    return cons([sym("v-dup-gpr"), sym("s4"), vd, 14], xa_sba_li32(14, v, acc))

# Broadcast space-separated `vd val` pairs from string `s[i..n)`.
# local
def xa_sba_dups_lp(s, i, n, acc):
    if (i >= n):
        return acc
    else:
        s1 = string_find(s, " ", i)
        s2 = string_find(s, " ", al_wrap((s1 + 1)))
        e = (n if (s2 < 0) else s2)
        return xa_sba_dups_lp(s, al_wrap((e + 1)), n, xa_sba_dup(xa_sba_du(s, i, s1, 0), xa_sba_du(s, al_wrap((s1 + 1)), e, 0), acc))

# Broadcast space-separated `vd val` pairs from string `s` onto `acc`.
# local
def xa_sba_dups(s, acc):
    if al_equal(s, ""):
        return acc
    else:
        return xa_sba_dups_lp(s, 0, al_len(s), acc)

# Emit NEON `shl.4s vd, vn, #s`.
# local
def xa_sba_shl(vd, vn, s, acc):
    return cons(xa_r4a_r2((1327518720 | al_wrap((s << 16))), vd, vn), acc)

# Emit NEON `sshr.4s vd, vn, #s`.
# local
def xa_sba_sshr(vd, vn, s, acc):
    return cons(xa_r4a_r2((1327498240 | al_wrap((al_wrap((32 - s)) << 16))), vd, vn), acc)

# Emit NEON unsigned 32x32->64 high-multiply `(vn * vm) >> sh` into `vd` using scratch `t0, t1`.
# local
def xa_sba_mulhi(vd, vn, vm, sh, t0, t1, acc):
    a0 = cons(xa_r4a_r3(1856028672, t1, vn, vm), cons(xa_r4a_r3(782286848, t0, vn, vm), acc))
    if al_num_eq(sh, 32):
        return cons(xa_r4a_r3(1317033984, vd, t0, t1), a0)
    else:
        shw = (1866466304 | al_wrap((al_wrap((64 - sh)) << 16)))
        return cons(
            xa_r4a_r3(1317017600, vd, t0, t1),
            cons(xa_r4a_r2(shw, t1, t1), cons(xa_r4a_r2(shw, t0, t0), a0))
        )

# Emit branchless lane-wise `vx == 0 ? 1 : 0` into `vd` (`vz = 0`, `v1 = 1`).
# local
def xa_sba_isz(vd, vx, vz, v1, vt, acc):
    return cons(
        [sym("v-eor"), sym("b16"), vd, vd, v1],
        cons(
            [sym("v-ushr"), sym("s4"), vd, vd, 31],
            cons([sym("v-orr"), sym("b16"), vd, vx, vt], cons([sym("v-sub"), sym("s4"), vt, vz, vx], acc))
        )
    )

# Emit 4-key scalar `fmix64` spilling lo32 / (hi32 | 1) to `[sp + 0..31]`.
# local
def xa_sba_fmix4(k, acc):
    if (k >= 4):
        return acc
    else:
        return xa_sba_fmix4((k + 1), cons(
            [sym("str-w"), 6, 31, (16 + (k * 4))],
            xa_sba_s(
                "ubfm 6 6 32 63;movz 7 1 0;or 6 6 7",
                cons(
                    [sym("str-w"), 6, 31, (k * 4)],
                    xa_sba_s(
                        "eor-r 6 6 14;ubfm 7 6 33 63;eor-r 6 6 7;mul 6 6 12;ubfm 7 6 33 63;eor-r 6 6 7;mul 6 6 13;ubfm 7 6 33 63;eor-r 6 6 7",
                        cons([sym("ldr-x"), 6, 2, (k * 8)], acc)
                    )
                )
            )
        ))

# Emit 4-lane NEON Murmur3 finalizer + Lemire fast-range column index into `vd`.
# local
def xa_sba_col4(vd, vn, acc):
    return xa_sba_mulhi(vd, vd, 22, 32, 4, 5, (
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
                                                                    cons([sym("v-eor"), sym("b16"), vd, vd, 4], __th_8)
                                                            )(cons([sym("v-ushr"), sym("s4"), 4, vd, 16], __th_7))
                                                    )(cons([sym("v-mul"), sym("s4"), vd, vd, 21], __th_6))
                                            )(cons([sym("v-eor"), sym("b16"), vd, vd, 4], __th_5))
                                    )(cons([sym("v-ushr"), sym("s4"), 4, vd, 13], __th_4))
                            )(cons([sym("v-mul"), sym("s4"), vd, vd, 20], __th_3))
                    )(cons([sym("v-eor"), sym("b16"), vd, vn, 4], __th_2))
            )(cons([sym("v-ushr"), sym("s4"), 4, vn, 16], __th_1))
    )(acc))

# Emit one CMS3 row saturating-add (`add-p`) or running-min lookup for lane offset `o`.
# local
def xa_sba_cms_row(r, o, base, add_p, acc):
    return xa_sba_s(
        ("ldr-w 7 6 0;sbfm 7 7 0 31;add-r 7 7 15;cmp-r 7 16;csel 7 16 7 \"gt\";str-w 7 6 0" if al_truthy(add_p) else ("ldr-w 7 6 0;sbfm 7 7 0 31" if al_num_eq(r, 0) else "ldr-w 8 6 0;sbfm 8 8 0 31;cmp-r 8 7;csel 7 8 7 \"lt\"")),
        cons(
            [sym("add-r"), 6, base, 6],
            cons([sym("ubfm"), 6, 6, 62, 61], cons([sym("ldr-w"), 6, 31, ((r * 16) + o)], acc))
        )
    )

# Apply 4-key CMS3 row updates or unbiased min-sum accumulation across all 3 rows.
# local
def xa_sba_cms_apply4(j, add_p, acc):
    if (j >= 4):
        return acc
    else:
        o = (j * 4)
        a1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_sba_cms_row(2, o, 11, add_p, __th_3)
                        )(xa_sba_cms_row(1, o, 10, add_p, __th_2))
                )(xa_sba_cms_row(0, o, 1, add_p, __th_1))
        )(acc)
        return xa_sba_cms_apply4((j + 1), add_p, (a1 if al_truthy(add_p) else xa_sba_s("add-r 7 7 16;add-r 15 15 7", a1)))

# Emit 4-key NEON CMS3 add (`add-p = t`) or query-sum (`add-p = nil`) loop body.
# local
def xa_sba_cms_loop(lbl_l, add_p, acc):
    __th_1 = cons([sym("lbl"), lbl_l], acc)
    __th_2 = xa_sba_fmix4(0, __th_1)
    __th_3 = xa_sba_s("add-i 2 2 32;lq 0 31 0;lq 1 31 16;v-add s4 2 0 1;v-add s4 3 2 1", __th_2)
    __th_4 = xa_sba_col4(0, 0, __th_3)
    __th_5 = xa_sba_col4(2, 2, __th_4)
    __th_6 = xa_sba_col4(3, 3, __th_5)
    __th_7 = xa_sba_s("sq 0 31 0;sq 2 31 16;sq 3 31 32", __th_6)
    __th_8 = xa_sba_cms_apply4(0, add_p, __th_7)
    __th_9 = cons([sym("sub-i"), 17, 17, 4], __th_8)
    __th_10 = cons([sym("cbnz"), 17, lbl_l], __th_9)
    return xa_sba_s(
        (
            "add-i 31 31 64;mov-rr 0 4;b .Lqh"
            if al_truthy(add_p)
            else "add-i 31 31 64;mov-rr 0 15;b .Lqh"
        ),
        __th_10
    )

# Emit one unary or binary 4-lane NEON vector loop arm (`op` in `2..6`).
# local
def xa_sba_op_loop(le, ll, two_p, pre, body, acc):
    __th_1 = cons([sym("lbl"), le], acc)
    __th_2 = xa_sba_s(
        (
            "mov-rr 6 2;mov-rr 7 3;mov-rr 8 1;mov-rr 9 4"
            if al_truthy(two_p)
            else "mov-rr 6 2;mov-rr 7 1;mov-rr 8 4"
        ),
        __th_1
    )
    __th_3 = xa_sba_dups(pre, __th_2)
    __th_4 = cons([sym("lbl"), ll], __th_3)
    __th_5 = xa_sba_s(("ldr-q 0 6 0;ldr-q 1 7 0" if al_truthy(two_p) else "ldr-q 0 6 0"), __th_4)
    __th_6 = xa_sba_s(body, __th_5)
    __th_7 = xa_sba_s(
        (
            "str-q 0 8 0;add-i 6 6 16;add-i 7 7 16;add-i 8 8 16;sub-i 9 9 4"
            if al_truthy(two_p)
            else "str-q 0 7 0;add-i 6 6 16;add-i 7 7 16;sub-i 8 8 4"
        ),
        __th_6
    )
    __th_8 = cons([sym("cbnz"), (9 if al_truthy(two_p) else 8), ll], __th_7)
    return xa_sba_s("mov-rr 0 4;b .Lqh", __th_8)

# Emit AArch64 NEON `rt_simd_batch_hw(x0=opm, x1=p0, x2=p1, x3=p2, x4=p3, x5=p4) -> x0`.
# local
def xa_a64_simd_batch_ir(lbl):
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
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    xa_sba_s("lbl .LqB;movn 0 0 0;lbl .Lqh;str-x 31 28 224;ret", __th_60)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xa_sba_cms_loop(".Lq6b", None, __th_59))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xa_sba_li32(16, 2147483648, __th_58))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xa_sba_s("lbl .Lq5p;mov-rr 14 5;movz 15 0 0", __th_57))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xa_sba_cms_loop(".Lq6a", True, __th_56))
                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xa_sba_li32(16, 2147483647, __th_55))
                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xa_sba_s("v-dup-gpr s4 22 3;cmp-i 0 8;bcond \"eq\" .Lq5p;ldr-x 14 5 0;ldr-x 15 5 8", __th_54))
                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xa_sba_dups("20 2246822507 21 3266489909", __th_53))
                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xa_sba_s(
                                                                                                                                                                                                                                                                                                                                                                                                                                            "lbl .Lq5i;b .Lq5o;lbl .Lq5j;lbl .Lq5o;sub-i 31 31 64;ubfm 10 3 62 61;add-r 10 1 10;ubfm 11 3 61 60;add-r 11 1 11;movz 12 36045 0;movk 12 60757 1;movk 12 45015 2;movk 12 65361 3;movz 13 60499 0;movk 13 6789 1;movk 13 47614 2;movk 13 50382 3;mov-rr 17 4",
                                                                                                                                                                                                                                                                                                                                                                                                                                            __th_52
                                                                                                                                                                                                                                                                                                                                                                                                                                        ))
                                                                                                                                                                                                                                                                                                                                                                                                                            )(xa_sba_op_loop(".Lq5h", ".Lq69", None, "", "r2 1329288192 0 0;u 0 0 27", __th_51))
                                                                                                                                                                                                                                                                                                                                                                                                                    )(xa_sba_op_loop(".Lq5g", ".Lq68", None, "", "r2 1329026048 0 0;u 0 0 28", __th_50))
                                                                                                                                                                                                                                                                                                                                                                                                            )(xa_sba_op_loop(".Lq5f", ".Lq67", None, "", "r2 1329005568 0 0", __th_49))
                                                                                                                                                                                                                                                                                                                                                                                                    )(xa_sba_op_loop(".Lq5e", ".Lq66", True, "", "v-smin s4 0 0 1", __th_48))
                                                                                                                                                                                                                                                                                                                                                                                            )(xa_sba_op_loop(".Lq5d", ".Lq65", True, "16 2147483648", "e 0 0 16;e 1 1 16;r3 1855982592 0 0 1;e 0 0 16", __th_47))
                                                                                                                                                                                                                                                                                                                                                                                    )(xa_sba_s(
                                                                                                                                                                                                                                                                                                                                                                                            "u 0 0 27;s 3 2 21;u 3 3 31;s 1 1 3;a 1 1 16;u 4 1 2;m 5 4 19;u 5 5 21;s 4 4 5;u 5 5 2;a 4 4 5;s 2 2 21;m 5 3 26;a 2 2 5;m 2 2 20;a 2 2 24;m 2 2 22;u 2 2 16;m 1 1 23;a 1 1 4;a 2 2 0;a 0 1 2;s 0 0 25;sq 0 7 0;add-i 6 6 16;add-i 7 7 16;sub-i 8 8 4;nz 8 .Lq5n;mov-rr 0 4;b .Lqh",
                                                                                                                                                                                                                                                                                                                                                                                            __th_46
                                                                                                                                                                                                                                                                                                                                                                                        ))
                                                                                                                                                                                                                                                                                                                                                                            )(xa_sba_shl(0, 0, 27, __th_45))
                                                                                                                                                                                                                                                                                                                                                                    )(xa_sba_s("u 2 2 28", __th_44))
                                                                                                                                                                                                                                                                                                                                                            )(xa_sba_shl(2, 0, 23, __th_43))
                                                                                                                                                                                                                                                                                                                                                    )(xa_sba_sshr(1, 0, 9, __th_42))
                                                                                                                                                                                                                                                                                                                                            )(xa_sba_s("lbl .Lq5n;lq 0 6 0", __th_41))
                                                                                                                                                                                                                                                                                                                                    )(xa_sba_dups("16 3200 20 153 22 13108 23 365 25 1888245 26 12", __th_40))
                                                                                                                                                                                                                                                                                                                            )(xa_sba_s(
                                                                                                                                                                                                                                                                                                                                    "cmp-r 8 9;bcond \"hi\" .LqB;r2 1857071104 0 17;r2 505806848 8 0;cmp-i 8 44;bcond \"hi\" .LqB;mov-rr 6 2;mov-rr 7 1;mov-rr 8 4",
                                                                                                                                                                                                                                                                                                                                    __th_39
                                                                                                                                                                                                                                                                                                                                ))
                                                                                                                                                                                                                                                                                                                    )(xa_sba_li32(9, 203199, __th_38))
                                                                                                                                                                                                                                                                                                            )(xa_sba_s(
                                                                                                                                                                                                                                                                                                                    "n 3 3 1;s 5 5 3;a 0 0 5;r3 1856005120 17 17 0;add-i 6 6 16;sub-i 7 7 4;nz 7 .Lq5m;r2 1857071104 0 16;r2 505806848 8 0",
                                                                                                                                                                                                                                                                                                                    __th_37
                                                                                                                                                                                                                                                                                                                ))
                                                                                                                                                                                                                                                                                                    )(xa_sba_shl(5, 3, 1, __th_36))
                                                                                                                                                                                                                                                                                            )(xa_sba_s("u 4 2 3;a 4 2 4;n 4 4 22;a 0 0 25;s 0 0 4", __th_35))
                                                                                                                                                                                                                                                                                    )(xa_sba_isz(3, 3, 23, 22, 4, __th_34))
                                                                                                                                                                                                                                                                            )(xa_sba_s("o 3 3 5;n 1 1 3;s 3 2 24", __th_33))
                                                                                                                                                                                                                                                                    )(xa_sba_isz(5, 5, 23, 22, 4, __th_32))
                                                                                                                                                                                                                                                            )(xa_sba_s("m 4 5 20;s 3 3 4;s 4 23 3;o 3 3 4;u 3 3 31;n 5 5 21", __th_31))
                                                                                                                                                                                                                                                    )(xa_sba_isz(1, 1, 23, 22, 4, __th_30))
                                                                                                                                                                                                                                            )(xa_sba_s(
                                                                                                                                                                                                                                                    "r3 1856005120 17 17 4;s 4 0 22;r3 1856005120 17 17 4;a 3 3 22;u 4 3 2;m 5 4 19;u 5 5 21;n 1 3 21",
                                                                                                                                                                                                                                                    __th_29
                                                                                                                                                                                                                                                ))
                                                                                                                                                                                                                                    )(xa_sba_shl(4, 4, 2, __th_28))
                                                                                                                                                                                                                            )(xa_sba_s("u 0 0 27;a 3 1 18;r3 1856005120 16 16 3;s 4 2 22", __th_27))
                                                                                                                                                                                                                    )(xa_sba_shl(0, 0, 27, __th_26))
                                                                                                                                                                                                            )(xa_sba_s("u 2 2 28", __th_25))
                                                                                                                                                                                                    )(xa_sba_shl(2, 0, 23, __th_24))
                                                                                                                                                                                            )(xa_sba_sshr(1, 0, 9, __th_23))
                                                                                                                                                                                    )(xa_sba_s("lbl .Lq5m;lq 0 6 0", __th_22))
                                                                                                                                                                            )(xa_sba_dups("16 0 17 0 18 3199 19 83887 20 100 21 3 22 1 23 0 24 2 25 14", __th_21))
                                                                                                                                                                    )(xa_sba_s(
                                                                                                                                                                            "o 5 5 3;o 0 5 0;sq 0 7 0;add-i 6 6 16;add-i 7 7 16;sub-i 8 8 4;nz 8 .Lq5l;mov-rr 0 4;b .Lqh;lbl .Lq5c;mov-rr 6 2;mov-rr 7 4",
                                                                                                                                                                            __th_20
                                                                                                                                                                        ))
                                                                                                                                                            )(xa_sba_shl(3, 3, 5, __th_19))
                                                                                                                                                    )(xa_sba_shl(5, 5, 9, __th_18))
                                                                                                                                            )(xa_sba_s(
                                                                                                                                                    "u 0 0 16;m 0 0 23;u 0 0 26;a 0 0 28;a 4 3 24;u 4 4 4;m 5 1 25;a 5 5 2;a 5 5 4;s 5 5 26;m 1 4 27;s 3 3 1",
                                                                                                                                                    __th_17
                                                                                                                                                ))
                                                                                                                                    )(xa_sba_shl(0, 0, 16, __th_16))
                                                                                                                            )(xa_sba_s("m 3 2 20;s 0 0 3;u 0 0 2;m 0 0 21;a 0 0 22;u 3 0 16", __th_15))
                                                                                                                    )(xa_sba_mulhi(2, 0, 19, 32, 3, 4, __th_14))
                                                                                                            )(xa_sba_s("a 0 0 24", __th_13))
                                                                                                    )(xa_sba_shl(0, 0, 2, __th_12))
                                                                                            )(xa_sba_s("m 2 1 18;s 0 0 2;u 0 0 2", __th_11))
                                                                                    )(xa_sba_mulhi(1, 0, 17, 42, 2, 3, __th_10))
                                                                            )(xa_sba_s("a 0 0 24", __th_9))
                                                                    )(xa_sba_shl(0, 0, 2, __th_8))
                                                            )(xa_sba_s("lbl .Lq5l;lq 0 6 0;a 0 0 16", __th_7))
                                                    )(xa_sba_dups("16 1888244 17 30103606 18 146097 19 2939745 20 1461 21 2141 22 197913 23 31345 24 3 25 100 26 3200 27 12 28 1", __th_6))
                                            )(xa_sba_s("cmp-r 8 9;bcond \"hi\" .LqB;mov-rr 6 2;mov-rr 7 1;mov-rr 8 4", __th_5))
                                    )(xa_sba_li32(9, 74217275, __th_4))
                            )(xa_sba_s(
                                    "lbl .Lq5k;lq 0 6 0;a 0 0 16;r3 1856005120 17 17 0;add-i 6 6 16;sub-i 7 7 4;nz 7 .Lq5k;r2 1857071104 0 17;r2 505806848 8 0",
                                    __th_3
                                ))
                    )(xa_sba_dups("16 1887938 17 0", __th_2))
            )(xa_sba_s(
                    "ubfm 0 0 0 7;cmp-i 0 0;bcond \"eq\" .Lq5b;cmp-i 0 1;bcond \"eq\" .Lq5c;cmp-i 0 2;bcond \"eq\" .Lq5d;cmp-i 0 3;bcond \"eq\" .Lq5e;cmp-i 0 4;bcond \"eq\" .Lq5f;cmp-i 0 5;bcond \"eq\" .Lq5g;cmp-i 0 6;bcond \"eq\" .Lq5h;cmp-i 0 7;bcond \"eq\" .Lq5i;cmp-i 0 8;bcond \"eq\" .Lq5j;movz 0 0 0;b .Lqh;lbl .Lq5b;mov-rr 6 2;mov-rr 7 4",
                    __th_1
                ))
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
    elif al_equal(fname, "rt_simd_batch_hw"):
        return xa_a64_simd_batch_ir(lbl)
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

