# [Alien pure view (python) | 116 fns, 0 structs | 0 effectful]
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
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Parse unsigned decimal integer in `s[i..e)`.
def xa_sba_du(s, i, e, acc):
    if (i >= e):
        return acc
    else:
        return xa_sba_du(s, al_wrap((i + 1)), e, al_wrap((al_wrap((acc * 10)) + al_wrap((al_at(s, i) - 48)))))

# Parse one AArch64 IR token (signed/unsigned int, `.label`, `:str`, quoted string, or symbol) from `s[i..nx)`.
# local
def xa_sba_tok(s, i, nx):
    b0 = al_at(s, i)
    if ((b0 >= 48) and (b0 <= 57)):
        return xa_sba_du(s, i, nx, 0)
    elif (al_num_eq(b0, 45) and
        (al_wrap((i + 1)) < nx) and
        (al_at(s, al_wrap((i + 1))) >= 48) and
        (al_at(s, al_wrap((i + 1))) <= 57)):
        return al_wrap((0 - xa_sba_du(s, al_wrap((i + 1)), nx, 0)))
    elif al_num_eq(b0, 46):
        return al_sub(s, i, nx)
    elif al_num_eq(b0, 58):
        return al_sub(s, al_wrap((i + 1)), nx)
    elif al_num_eq(b0, 34):
        return al_sub(s, al_wrap((i + 1)), al_wrap((nx - 1)))
    else:
        return string_to_symbol(al_sub(s, i, nx))

# Split one space-delimited AArch64 instruction in `s[i..e)` into an IR list.
# local
def xa_sba_ins(s, i, e, acc):
    if (i >= e):
        return reverse(acc)
    else:
        sp = string_find(s, " ", i)
        nx = (e if ((sp < 0) or (sp > e)) else sp)
        return xa_sba_ins(s, al_wrap((nx + 1)), e, cons(xa_sba_tok(s, i, nx), acc))

# Decode semicolon-delimited AArch64 IR and compact NEON shorthands (`a/s/m/u/o/e/n/r2/r3`) onto `acc`.
# local
def xa_sba_slp(s, i, n, acc):
    if (i >= n):
        return acc
    else:
        sc = string_find(s, ";", i)
        e = (n if (sc < 0) else sc)
        ins = xa_sba_ins(s, i, e, None)
        op = head(ins)
        r = tail(ins)
        return xa_sba_slp(s, al_wrap((e + 1)), n, cons(
            (lambda __xar_k: (xa_r4a_r2(head(r), head(tail(r)), nth(2, r)) if al_equal(__xar_k, sym("r2")) else (xa_r4a_r3(head(r), head(tail(r)), nth(2, r), nth(3, r)) if al_equal(__xar_k, sym("r3")) else (cons(sym("v-add"), cons(sym("s4"), r)) if al_equal(__xar_k, sym("a")) else (cons(sym("v-sub"), cons(sym("s4"), r)) if al_equal(__xar_k, sym("s")) else (cons(sym("v-mul"), cons(sym("s4"), r)) if al_equal(__xar_k, sym("m")) else (cons(sym("v-ushr"), cons(sym("s4"), r)) if al_equal(__xar_k, sym("u")) else (cons(sym("v-orr"), cons(sym("b16"), r)) if al_equal(__xar_k, sym("o")) else (cons(sym("v-eor"), cons(sym("b16"), r)) if al_equal(__xar_k, sym("e")) else (cons(sym("v-and"), cons(sym("b16"), r)) if al_equal(__xar_k, sym("n")) else (cons(sym("lbl"), r) if al_equal(__xar_k, sym("l")) else ([sym("bcond"), str(head(r)), head(tail(r))] if al_equal(__xar_k, sym("bc")) else (cons(sym("str-x"), r) if al_equal(__xar_k, sym("sx")) else (cons(sym("ldr-x"), r) if al_equal(__xar_k, sym("lx")) else (cons(sym("str-w"), r) if al_equal(__xar_k, sym("sw")) else (cons(sym("ldr-w"), r) if al_equal(__xar_k, sym("lw")) else (cons(sym("ldr-b"), r) if al_equal(__xar_k, sym("lb")) else (cons(sym("add-i"), r) if al_equal(__xar_k, sym("ai")) else (cons(sym("sub-i"), r) if al_equal(__xar_k, sym("si")) else (cons(sym("add-r"), r) if al_equal(__xar_k, sym("ar")) else (cons(sym("sub-r"), r) if al_equal(__xar_k, sym("sr")) else (cons(sym("add-r-lsl"), r) if al_equal(__xar_k, sym("al")) else (cons(sym("cmp-i"), r) if al_equal(__xar_k, sym("ci")) else (cons(sym("cmp-r"), r) if al_equal(__xar_k, sym("cr")) else (cons(sym("movz"), r) if al_equal(__xar_k, sym("mz")) else (cons(sym("mov-rr"), r) if al_equal(__xar_k, sym("mr")) else (cons(sym("ubfm"), r) if al_equal(__xar_k, sym("ub")) else (cons(sym("sbfm"), r) if al_equal(__xar_k, sym("sb")) else (cons(sym("raw-u32"), r) if al_equal(__xar_k, sym("ru")) else (cons(sym("ldr-q"), r) if al_equal(__xar_k, sym("lq")) else (cons(sym("str-q"), r) if al_equal(__xar_k, sym("sq")) else (cons(sym("cbz"), r) if al_equal(__xar_k, sym("cz")) else (cons(sym("cbnz"), r) if al_equal(__xar_k, sym("nz")) else (cons(sym("lslv"), r) if al_equal(__xar_k, sym("lv")) else (cons(sym("orr-r"), r) if al_equal(__xar_k, sym("or")) else (xa_r4a_r2(3175088128, head(r), head(tail(r))) if al_equal(__xar_k, sym("q0")) else (xa_r4a_r2(789095424, head(r), head(tail(r))) if al_equal(__xar_k, sym("q1")) else (xa_r4a_r2(773924864, head(r), head(tail(r))) if al_equal(__xar_k, sym("q2")) else (xa_r4a_r2(1308756992, head(r), head(tail(r))) if al_equal(__xar_k, sym("q3")) else (xa_r4a_r2(4248829952, head(r), head(tail(r))) if al_equal(__xar_k, sym("q4")) else (xa_r4a_r2(1862837248, head(r), head(tail(r))) if al_equal(__xar_k, sym("q5")) else (xa_r4a_r2(1847666688, head(r), head(tail(r))) if al_equal(__xar_k, sym("q6")) else (xa_r4a_r2(1019282432, head(r), head(tail(r))) if al_equal(__xar_k, sym("q7")) else (xa_r4a_r2(1308691456, head(r), head(tail(r))) if al_equal(__xar_k, sym("q8")) else (xa_r4a_r2(1308888064, head(r), head(tail(r))) if al_equal(__xar_k, sym("q9")) else (xa_r4a_r2(1015088128, head(r), head(tail(r))) if al_equal(__xar_k, sym("qa")) else (xa_r4a_r2(252748800, head(r), head(tail(r))) if al_equal(__xar_k, sym("qb")) else (xa_r4a_r2(1326490624, head(r), head(tail(r))) if al_equal(__xar_k, sym("qc")) else (xa_r4a_r2(3170893824, head(r), head(tail(r))) if al_equal(__xar_k, sym("qd")) else (xa_r4a_r2(1309162496, head(r), head(tail(r))) if al_equal(__xar_k, sym("qe")) else (xa_r4a_r2(4244635648, head(r), head(tail(r))) if al_equal(__xar_k, sym("qf")) else (xa_r4a_r3(1319146496, head(r), head(tail(r)), nth(2, r)) if al_equal(__xar_k, sym("p0")) else (xa_r4a_r3(1314954240, head(r), head(tail(r)), nth(2, r)) if al_equal(__xar_k, sym("p1")) else (xa_r4a_r3(1847591936, head(r), head(tail(r)), nth(2, r)) if al_equal(__xar_k, sym("p2")) else (xa_r4a_r3(1847620608, head(r), head(tail(r)), nth(2, r)) if al_equal(__xar_k, sym("p3")) else (xa_r4a_r3(1317021696, head(r), head(tail(r)), nth(2, r)) if al_equal(__xar_k, sym("p4")) else (xa_r4a_r3(1317038080, head(r), head(tail(r)), nth(2, r)) if al_equal(__xar_k, sym("p5")) else (xa_r4a_r3(1319115776, head(r), head(tail(r)), nth(2, r)) if al_equal(__xar_k, sym("p6")) else (xa_r4a_r3(1319148544, head(r), head(tail(r)), nth(2, r)) if al_equal(__xar_k, sym("p7")) else ins)))))))))))))))))))))))))))))))))))))))))))))))))))))))))))(op),
            acc
        ))

# Emit semicolon-delimited AArch64 instruction string `s` onto `acc`.
def xa_sba_s(s, acc):
    if al_equal(s, ""):
        return acc
    else:
        return xa_sba_slp(s, 0, al_len(s), acc)

# Emit exact 2-byte (bpp==2), 3-byte (bpp==3), or 4-byte (bpp==4) store of w12 to [x1], advance by x5 (bpp).
# local
def xa_r5a_png_st_px(l23, lnext, lloop, acc):
    __th_1 = acc
    __th_2 = xa_sba_s("ci 5 4", __th_1)
    __th_3 = cons([sym("bcond"), "ne", l23], __th_2)
    __th_4 = xa_sba_s("sw 12 1 0", __th_3)
    __th_5 = cons([sym("b"), lnext], __th_4)
    __th_6 = cons([sym("lbl"), l23], __th_5)
    __th_7 = xa_sba_s("str-h 12 1 0;ci 5 2", __th_6)
    __th_8 = cons([sym("bcond"), "eq", lnext], __th_7)
    __th_9 = xa_sba_s("ub 13 12 16 23;str-b 13 1 2", __th_8)
    __th_10 = cons([sym("lbl"), lnext], __th_9)
    __th_11 = xa_sba_s("ar 1 1 5;ar 2 2 5;ar 3 3 5;ar 6 6 5;ai 7 6 4;cr 7 4", __th_10)
    return cons([sym("bcond"), "ls", lloop], __th_11)

# Emit PNG bpp=1 tight register loops for Sub/FirstPaeth (1/6), Avg (3), FirstRowAvg (5, never loads pp), Paeth (4).
# local
def xa_r5a_png_bpp1_onto(acc):
    __th_1 = acc
    return xa_sba_s("l .Lq0m;cz 4 .Lqc;ci 0 1;bc eq .LqC;ci 0 6;bc eq .LqC;ci 0 3;bc eq .Lq0n;ci 0 5;bc eq .Lq0o;ci 0 4;bc ne .Lqc;mz 6 0 0;mz 7 0 0;mr 8 4;l .Lq0p;lb 9 3 0;sr 10 9 7;sr 11 6 7;ar 12 10 11;ci 10 0;bc ge .Lq0q;sr 10 31 10;l .Lq0q;ci 11 0;bc ge .Lq0r;sr 11 31 11;l .Lq0r;ci 12 0;bc ge .Lq0s;sr 12 31 12;l .Lq0s;mr 13 6;cr 11 10;bc ge .Lq0t;mr 10 11;mr 13 9;l .Lq0t;cr 12 10;bc ge .Lq0u;mr 13 7;l .Lq0u;lb 14 2 0;ar 13 13 14;ub 6 13 0 7;str-b 6 1 0;mr 7 9;ai 1 1 1;ai 2 2 1;ai 3 3 1;si 8 8 1;nz 8 .Lq0p;mr 0 4;b .Lq4;l .LqC;mz 6 0 0;mr 7 4;l .Lq0v;lb 8 2 0;ar 6 6 8;ub 6 6 0 7;str-b 6 1 0;ai 1 1 1;ai 2 2 1;si 7 7 1;nz 7 .Lq0v;mr 0 4;b .Lq4;l .Lq0n;mz 6 0 0;mr 7 4;l .Lq0w;lb 8 2 0;lb 9 3 0;ar 6 6 9;ub 6 6 1 63;ar 6 6 8;ub 6 6 0 7;str-b 6 1 0;ai 1 1 1;ai 2 2 1;ai 3 3 1;si 7 7 1;nz 7 .Lq0w;mr 0 4;b .Lq4;l .Lq0o;mz 6 0 0;mr 7 4;l .Lq0x;lb 8 2 0;ub 6 6 1 63;ar 6 6 8;ub 6 6 0 7;str-b 6 1 0;ai 1 1 1;ai 2 2 1;si 7 7 1;nz 7 .Lq0x;mr 0 4;b .Lq4", __th_1)

# Emit AArch64 `flt 7` (pal8 RGB24 single/multi-row, nrows=x15), `flt 8` (pal8 RGBA32), `flt 12` (i32->u8 + bpp=3 2-lit pack).
# Entry: x1=dp, x2=rp, x3=pp, x4=rb, x5=bpp, x15=nrows (for flt 7). Uses only caller-saved x0..x17 + v0..v1!
# local
def xa_r5a_png_ext_onto(acc):
    __th_1 = acc
    return xa_sba_s("l .Lq0y;mz 10 0 0;l .Lq0z;cz 15 .Lq0A;lb 6 2 0;nz 6 .LqE;ai 2 2 1;l .Lq0A;mr 9 4;l .Lq0B;ci 9 5;bc lo .LqF;lb 11 2 0;ldr-rw 12 3 11 1;or 10 10 12;sw 12 1 0;lb 11 2 1;ldr-rw 12 3 11 1;or 10 10 12;ai 6 1 3;sw 12 6 0;lb 11 2 2;ldr-rw 12 3 11 1;or 10 10 12;ai 6 1 6;sw 12 6 0;lb 11 2 3;ldr-rw 12 3 11 1;or 10 10 12;ai 6 1 9;sw 12 6 0;ai 2 2 4;ai 1 1 12;si 9 9 4;b .Lq0B;l .LqF;cz 9 .Lq0C;lb 11 2 0;ldr-rw 12 3 11 1;or 10 10 12;str-h 12 1 0;ub 13 12 16 23;str-b 13 1 2;ai 2 2 1;ai 1 1 3;si 9 9 1;b .LqF;l .Lq0C;ci 15 1;bc le .Lq0D;si 15 15 1;b .Lq0z;l .Lq0D;sb 10 10 0 31;ci 10 0;bc lt .LqE;mr 0 4;b .Lqk;l .LqE;mz 0 1 0;sr 0 31 0;b .Lqk;l .Lq0E;mr 9 4;l .Lq0F;ci 9 4;bc lo .LqG;lb 11 2 0;ldr-rw 12 3 11 1;sw 12 1 0;lb 11 2 1;ldr-rw 12 3 11 1;sw 12 1 4;lb 11 2 2;ldr-rw 12 3 11 1;sw 12 1 8;lb 11 2 3;ldr-rw 12 3 11 1;sw 12 1 12;ai 2 2 4;ai 1 1 16;si 9 9 4;b .Lq0F;l .LqG;cz 9 .Lq0G;lb 11 2 0;ldr-rw 12 3 11 1;sw 12 1 0;ai 2 2 1;ai 1 1 4;si 9 9 1;b .LqG;l .Lq0G;mr 0 4;b .Lqk;l .Lq0H;ci 5 0;bc eq .Lq0I;ci 5 3;bc ne .Lq0J;l .Lq0I;mr 7 1;mr 9 4;l .Lq0K;ci 9 4;bc lo .LqH;q7 0 2;qa 0 1;si 9 9 4;b .Lq0K;l .LqH;cz 9 .Lq0L;lw 11 2 0;sw 11 1 0;ai 2 2 4;ai 1 1 4;si 9 9 1;b .LqH;l .Lq0L;ci 5 3;bc ne .LqI;mz 9 2047 0;mz 14 256 1;mz 15 512 1;l .Lq0M;ldr-rw 11 7 9 1;sr 12 11 14;cr 12 14;bc hs .Lql;ub 12 11 0 3;ci 12 10;bc hi .Lql;lsrv 13 9 12;ldr-rw 13 7 13 1;sr 16 13 14;cr 16 14;bc hs .Lql;ub 16 13 0 3;ar 12 12 16;ci 12 11;bc hi .Lql;ub 11 11 8 15;orr-r-lsl 12 12 11 8;ub 13 13 8 15;orr-r-lsl 12 12 13 16;or 12 12 15;str-rw 12 7 9 1;l .Lql;si 9 9 1;ci 9 0;bc ge .Lq0M;l .LqI;mr 0 4;b .Lqk;l .Lq0J;mr 9 4;l .Lq0N;cz 9 .LqI;lw 11 2 0;ub 12 11 0 7;ub 13 11 8 15;ub 14 11 16 23;ub 15 11 24 31;ci 5 2;bc ne .Lq0O;ar 12 12 13;ub 12 12 0 7;ar 14 14 13;ub 14 14 0 7;l .Lq0O;orr-r-lsl 14 14 13 8;orr-r-lsl 14 14 12 16;orr-r-lsl 14 14 15 24;sw 14 1 0;ai 2 2 4;ai 1 1 4;si 9 9 1;b .Lq0N", __th_1)

# Emit one unrolled branchless 1-lit/2-lit 11-bit lookup step for AArch64 flt 13 (x9=bb, x10=bc, x3=lt, x7=out).
# Uses x11=entry, x12/x13 scratch, x17=0x01000000, x16=0x02000000 (hoisted once per call!).
# local
def xa_r5a_inf_lit_step(mlbl, acc):
    __th_1 = acc
    __th_2 = xa_sba_s("ub 11 9 0 10;ldr-rw 11 3 11 1;sr 12 11 17;cr 12 16", __th_1)
    __th_3 = cons([sym("bcond"), "hs", mlbl], __th_2)
    return xa_sba_s("ub 12 11 0 3;lsrv 9 9 12;sr 10 10 12;ub 12 11 8 23;str-h 12 7 0;ub 12 11 24 31;ar 7 7 12", __th_3)

# Emit AArch64 `flt 13` (R5 DEFLATE fast inflate): zero stack frame (uses x0..x17 + v0), branchless 64b refill,
# 3x unrolled 1/2-lit 11-bit lt, 2-level sec, 10-bit dt, 16B NEON match copy + dup.16b/8h/4s dist=1/2/3/4 RLE!
# Entry: x1=dp, x2=rp(s_base), x3=pp(lt 16384B), x4=ocap. State at [x1+x4]: bp, olen, lb, ol.
# local
def xa_r5a_inflate_onto(acc):
    __th_1 = acc
    __th_2 = xa_sba_s("l .Lq5q;ar 4 1 4;lx 11 4 0;lx 7 4 8;lx 6 4 16;lx 8 4 24;ar 7 1 7;ar 8 1 8;ub 6 6 3 63;ar 6 2 6;ub 5 11 3 63;ar 5 2 5;mz 9 0 0;mz 10 0 0;ub 12 11 0 2;cz 12 .Lq0P;lb 9 5 0;lsrv 9 9 12;mz 10 8 0;sr 10 10 12;ai 5 5 1;l .Lq0P;mz 17 256 1;mz 16 512 1;l .Lq5;cr 5 6;bc hi .Lq0;cr 7 8;bc hi .Lq0;lx 12 5 0;lv 12 12 10;or 9 9 12;mz 12 63 0;sr 12 12 10;ub 12 12 3 63;ar 5 5 12;mz 12 56 0;or 10 10 12", __th_1)
    __th_3 = xa_r5a_inf_lit_step(".Lq0Q", __th_2)
    __th_4 = xa_r5a_inf_lit_step(".LqK", __th_3)
    __th_5 = xa_r5a_inf_lit_step(".LqK", __th_4)
    return xa_sba_s("b .Lq5;l .LqK;mz 12 2048 1;cr 11 12;bc lo .Lq0;ci 10 44;bc hs .LqL;cr 5 6;bc hi .Lq0;lx 12 5 0;lv 12 12 10;or 9 9 12;mz 12 63 0;sr 12 12 10;ub 12 12 3 63;ar 5 5 12;mz 12 56 0;or 10 10 12;b .LqL;l .Lq0Q;mz 12 2048 1;cr 11 12;bc lo .Lq0;l .LqL;mz 12 8192 1;cr 11 12;bc lo .LqM;ub 12 11 0 3;ci 12 1;bc lo .Lq0;ci 12 4;bc hi .Lq0;ub 13 11 4 15;mz 14 1 0;lv 14 14 12;si 14 14 1;ub 15 9 11 63;and-r 15 15 14;ar 13 13 15;ci 13 3072;bc hs .Lq0;ldr-rw 11 3 13 1;mz 12 2048 1;cr 11 12;bc hs .LqM;sr 12 11 17;cr 12 17;bc hs .Lq0;ub 12 11 0 3;ci 12 12;bc lo .Lq0;ub 13 11 8 15;str-b 13 7 0;ai 7 7 1;lsrv 9 9 12;sr 10 10 12;b .Lq5;l .LqM;mz 12 4096 1;cr 11 12;bc hs .Lq0;ub 12 11 0 3;cz 12 .Lq0;ub 13 11 22 24;lsrv 14 9 12;ar 15 12 13;mz 0 1 0;lv 0 0 13;si 0 0 1;and-r 14 14 0;ub 11 11 13 21;ar 11 11 14;si 12 11 1;ci 12 257;bc hi .Lq0;lsrv 14 9 15;ub 12 14 0 9;add-i12 13 3 3;ldr-rw 12 13 12 1;si 13 12 1;mz 0 4096 1;si 0 0 1;cr 13 0;bc hs .Lq0;ub 13 12 0 3;cz 13 .Lq0;lsrv 14 14 13;ub 0 12 24 27;ar 15 15 13;ar 15 15 0;cr 15 10;bc hi .Lq0;mz 13 1 0;lv 13 13 0;si 13 13 1;and-r 14 14 13;ub 12 12 9 23;ar 12 12 14;cz 12 .Lq0;sr 13 7 1;cr 12 13;bc hi .Lq0;lsrv 9 9 15;sr 10 10 15;mr 14 7;ar 7 7 11;sr 13 14 12;ci 12 16;bc lo .Lq0R;q7 0 13;qa 0 14;ci 11 16;bc le .Lq5;l .Lq0S;si 11 11 16;q7 0 13;qa 0 14;ci 11 16;bc gt .Lq0S;b .Lq5;l .Lq0R;ci 12 1;bc ne .Lq0T;lb 15 13 0;q8 0 15;b .LqN;l .Lq0T;ci 12 2;bc ne .Lq0U;ldr-h 15 13 0;q3 0 15;b .LqN;l .Lq0U;ci 12 4;bc ne .Lq0V;lw 15 13 0;q9 0 15;l .LqN;qa 0 14;ci 11 16;bc le .Lq5;l .Lq0W;si 11 11 16;qa 0 14;ci 11 16;bc gt .Lq0W;b .Lq5;l .Lq0V;ci 12 3;bc ne .Lq0X;lw 15 13 0;ub 15 15 0 23;orr-r-lsl 15 15 15 24;l .Lq0Y;sx 15 14 0;ai 14 14 6;si 11 11 6;ci 11 0;bc gt .Lq0Y;b .Lq5;l .Lq0X;ci 12 8;bc lo .LqP;l .Lq0Z;lx 15 13 0;sx 15 14 0;ai 13 13 8;ai 14 14 8;si 11 11 8;ci 11 0;bc gt .Lq0Z;b .Lq5;l .LqP;lb 15 13 0;str-b 15 14 0;ai 13 13 1;ai 14 14 1;si 11 11 1;ci 11 0;bc gt .LqP;b .Lq5;l .Lq0;sr 5 5 2;ub 5 5 61 60;sr 5 5 10;sx 5 4 0;sr 7 7 1;sx 7 4 8;mz 0 1 0;b .Lq10", __th_5)

# Broadcast 32-bit signed constant `c` into NEON `vd.4s` using x14 (`movz`/`movk` + `dup.4s`).
# local
def xa_r5a_dup_s4_full(vd, c, acc):
    u = (c & 4294967295)
    lo = (u & 65535)
    hi = (u >> 16)
    a0 = (
        cons([sym("movz"), 14, lo, 0], acc)
        if al_num_eq(hi, 0)
        else cons([sym("movk"), 14, hi, 1], cons([sym("movz"), 14, lo, 0], acc))
    )
    return cons(xa_r4a_r2(1308888064, vd, 14), a0)

# Hoist exact 16-bit JPEG BT.601 constants into v20..v23 (.8h): 13172 (R), -7471 (B), -22554 (G cb), 18734 (G cr).
# local
def xa_r5a_hoist_jpeg_ycc(acc):
    return xa_sba_s("mz 14 13172 0;q3 20 14;movn 14 7470 0;q3 21 14;movn 14 22553 0;q3 22 14;mz 14 18734 0;q3 23 14", acc)

# Fancy 4:2:0 chroma upsample (8+2 bytes at [r0] & [r1] -> 16 u16/s16 pixels in v_lo.8h & v_hi.8h; optional -128 if sub128).
# When sub128 is true (JPEG), uses hoisted v26.8b=3, v25.8h=3, v27.8h=-2040/-2041, v24.8h=-1/+1 and post-indexes r0,r1 by +8.
# local
def xa_r5a_fancy_ch(r0, r1, v_lo, v_hi, sub128, acc):
    if al_truthy(sub128):
        __th_1 = acc
        __th_2 = cons(xa_r4a_r2(4232060928, 0, r0), __th_1)
        __th_3 = cons(xa_r4a_r2(4232060928, 1, r1), __th_2)
        __th_4 = xa_sba_s("r3 773898240 30 0 26;r3 773853184 30 30 1", __th_3)
        __th_5 = cons(xa_r4a_r2(4232086528, 0, r0), __th_4)
        __th_6 = cons(xa_r4a_r2(4232086528, 1, r1), __th_5)
        __th_7 = xa_sba_s("r3 773898240 28 0 26;r3 773853184 28 28 1;v-ext 29 28 30 2;ru 1847486429;v-mov 31 27;r3 1314952192 31 29 25;v-add h8 28 31 28;r2 1327236096 28 28;v-add h8 30 31 30;v-add h8 30 30 24;r2 1327236096 30 30", __th_6)
        __th_8 = cons(xa_r4a_r3(1312831488, v_lo, 28, 30), __th_7)
        return cons(xa_r4a_r3(1312847872, v_hi, 28, 30), __th_8)
    else:
        __th_1 = acc
        __th_2 = cons([sym("ldr-d"), 0, r0, 0], __th_1)
        __th_3 = cons([sym("ldr-d"), 1, r1, 0], __th_2)
        __th_4 = xa_sba_s("q1 0 0;q1 1 1;v-add h8 28 0 0;v-add h8 28 28 0;v-add h8 28 28 1", __th_3)
        __th_5 = cons([sym("add-i"), 14, r0, 2], __th_4)
        __th_6 = cons([sym("add-i"), 15, r1, 2], __th_5)
        __th_7 = xa_sba_s("ldr-d 0 14 0;ldr-d 1 15 0;q1 0 0;q1 1 1;v-add h8 30 0 0;v-add h8 30 30 0;v-add h8 30 30 1;v-ext 29 28 30 2;ru 1847486429;v-add h8 31 29 29;v-add h8 31 31 29;v-add h8 31 31 27;v-add h8 28 31 28;r2 1864107008 28 28;v-add h8 30 31 30;r2 1864107008 30 30", __th_6)
        __th_8 = cons(xa_r4a_r3(1312831488, v_lo, 28, 30), __th_7)
        return cons(xa_r4a_r3(1312847872, v_hi, 28, 30), __th_8)

# Convert 8 pixels (vy.8h, vcb.8h signed, vcr.8h signed) -> R/G/B in v28/v29/v30 (.8h), bit-exact across all 256^3 triples!
# Uses 8-wide sqrdmulh.8h for R/B and smull/smlal+rshrn #16 for G; hoisted .8h: v20=13172, v21=-7471, v22=-22554, v23=18734.
# local
def xa_r5a_jpeg_ycc8(vy, vcb, vcr, acc):
    __th_1 = acc
    __th_2 = cons(xa_r4a_r3(1851831296, 28, vcr, 20), __th_1)
    __th_3 = cons([sym("v-add"), sym("h8"), 28, 28, vcr], __th_2)
    __th_4 = cons([sym("v-add"), sym("h8"), 28, 28, vy], __th_3)
    __th_5 = cons(xa_r4a_r3(1851831296, 30, vcb, 21), __th_4)
    __th_6 = cons([sym("v-add"), sym("h8"), 30, 30, vcb], __th_5)
    __th_7 = cons([sym("v-add"), sym("h8"), 30, 30, vcb], __th_6)
    __th_8 = cons([sym("v-add"), sym("h8"), 30, 30, vy], __th_7)
    __th_9 = cons(xa_r4a_r3(241221632, 2, vcb, 22), __th_8)
    __th_10 = cons(xa_r4a_r3(241205248, 2, vcr, 23), __th_9)
    __th_11 = xa_sba_s("r2 252742656 29 2", __th_10)
    __th_12 = cons(xa_r4a_r3(1314963456, 2, vcb, 22), __th_11)
    __th_13 = cons(xa_r4a_r3(1314947072, 2, vcr, 23), __th_12)
    __th_14 = xa_sba_s("r2 1326484480 29 2", __th_13)
    __th_15 = cons([sym("v-sub"), sym("h8"), 29, 29, vcr], __th_14)
    return cons([sym("v-add"), sym("h8"), 29, 29, vy], __th_15)

# Convert 8 pixels (vy.8h, vu.8h, vv.8h unsigned) -> R/G/B in v28/v29/v30 (8h) using exact 32b VP8 ITU-R BT.601!
# Hoisted constants: v20=19077, v21=26149, v22=6419, v23=13320, v24=33050, v25=-14234, v26=8708, v19=255(16b).
# local
def xa_r5a_vp8_yuv8(vy, vu, vv, acc):
    half = (lambda a, is_hi: (
        lambda uop, nop:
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
                                                                                            cons(xa_r4a_r2(nop, 30, 16), __th_10)
                                                                                    )(xa_sba_s("p7 16 3 24;r2 1329071104 16 16;a 16 16 2;a 16 16 18;r2 1329202176 16 16", __th_9))
                                                                            )(cons(xa_r4a_r2(nop, 29, 16), __th_8))
                                                                    )(xa_sba_s("p7 16 3 22;r2 1329071104 16 16;p7 17 31 23;r2 1329071104 17 17;s 16 2 16;s 16 16 17;a 16 16 26;r2 1329202176 16 16", __th_7))
                                                            )(cons(xa_r4a_r2(nop, 28, 16), __th_6))
                                                    )(xa_sba_s("p7 16 31 21;r2 1329071104 16 16;a 16 16 2;a 16 16 25;r2 1329202176 16 16", __th_5))
                                            )(cons(xa_r4a_r2(uop, 31, vv), __th_4))
                                    )(cons(xa_r4a_r2(uop, 3, vu), __th_3))
                            )(xa_sba_s("p7 2 2 20;r2 1329071104 2 2", __th_2))
                    )(cons(xa_r4a_r2(uop, 2, vy), __th_1))
            )(a)
    )((1863361536 if al_truthy(is_hi) else 789619712), (1314998272 if al_truthy(is_hi) else 241256448)))
    return half(half(acc, None), True)

# Convert 8 pixels (vy/vu/vv in 8h) -> R/G/B u8 directly into v16/v17/v18 (lo8 if !is-hi, hi8 if is-hi) via 8-wide 16-bit sqdmulh.8h!
# Bit-exact across all 256^3 (Y,U,V) triples. Hoisted 8h: v20=19077, v21=26149, v22=6419, v23=13320, v24=282, v25=-14234, v26=8708, v2=-17685.
# local
def xa_r5a_vp8_yuv8_h8(vy, vu, vv, is_hi, acc):
    qop = (1847666688 if al_truthy(is_hi) else 773924864)
    __th_1 = acc
    __th_2 = cons(xa_r4a_r2(1326928896, 28, vy), __th_1)
    __th_3 = cons(xa_r4a_r2(1326928896, 29, vu), __th_2)
    __th_4 = cons(xa_r4a_r2(1326928896, 30, vv), __th_3)
    __th_5 = xa_sba_s("r3 1314960384 28 28 20;r3 1314960384 31 30 21;v-add h8 3 28 25;v-add h8 31 3 31;r2 1327105024 31 31", __th_4)
    __th_6 = cons(xa_r4a_r2(qop, 16, 31), __th_5)
    __th_7 = xa_sba_s("r3 1314960384 31 29 22;r3 1314960384 3 30 23;v-sub h8 31 28 31;v-sub h8 31 31 3;v-add h8 31 31 26;r2 1327105024 31 31", __th_6)
    __th_8 = cons(xa_r4a_r2(qop, 17, 31), __th_7)
    __th_9 = xa_sba_s("r3 1314960384 31 29 24;v-add h8 3 28 2;v-add h8 31 3 31;r3 1314917376 31 31 29;r2 1327105024 31 31", __th_8)
    return cons(xa_r4a_r2(qop, 18, 31), __th_9)

# Emit AArch64 NEON `flt 10` color kernels: bpp=11/12 (JPEG 4:2:0 RGB24 st3.16b) & bpp=14/15 (VP8 fancy RGBA32 st4.16b)!
# bpp=12/14 accept a 32B pointer descriptor pp={u0p, u1p, v0p, v1p} for direct zero-copy planar I420 conversion!
# Entry: x1=dp, x2=yp, x3=c0p/pp, x4=rb, x5=bpp, x15=fbm>>12. Uses only x0..x17, v0..v7, v16..v31!
# local
def xa_r5a_color_onto(acc):
    __th_1 = acc
    __th_2 = xa_sba_s("l .Lq11;ci 4 20;bc lo .Lq2;si 6 4 4;ub 6 6 4 63;ub 6 6 60 59;cz 6 .Lq2;ub 7 15 0 3;ub 8 15 4 27;ci 5 11;bc eq .Lq12;ci 5 12;bc eq .Lq13;ci 5 15;bc eq .Lq14;ci 5 14;bc eq .Lq15;b .Lq2;l .Lq13;lx 9 3 8;lx 10 3 16;lx 11 3 24;lx 3 3 0;b .Lq16;l .Lq12;mr 9 3;ci 7 1;bc ne .Lq17;ar 9 3 8;b .LqQ;l .Lq17;ci 7 2;bc ne .LqQ;sr 9 3 8;l .LqQ;al 10 3 8 3;al 11 9 8 3;l .Lq16;ai 1 1 6;ai 2 2 2;mr 12 6", __th_1)
    __th_3 = xa_r5a_hoist_jpeg_ycc(__th_2)
    __th_4 = xa_sba_s("mz 14 3 0;q8 26 14;q3 25 14;movn 14 2039 0;movn 13 0 0;ci 7 3;bc ne .Lq18;movn 14 2040 0;mz 13 1 0;l .Lq18;q3 27 14;q3 24 13;l .Lq19", __th_3)
    __th_5 = xa_r5a_fancy_ch(3, 9, 4, 5, True, __th_4)
    __th_6 = xa_r5a_fancy_ch(10, 11, 6, 7, True, __th_5)
    __th_7 = xa_sba_s("q7 0 2;q5 1 0;q1 0 0", __th_6)
    __th_8 = xa_r5a_jpeg_ycc8(0, 4, 6, __th_7)
    __th_9 = xa_sba_s("q2 16 28;q2 17 29;q2 18 30", __th_8)
    __th_10 = xa_r5a_jpeg_ycc8(1, 5, 7, __th_9)
    __th_11 = xa_sba_s("q6 16 28;q6 17 29;q6 18 30;ru 1285505072;si 12 12 16;nz 12 .Lq19;mr 0 6;b .Lq9;l .Lq15;lx 9 3 8;lx 10 3 16;lx 11 3 24;lx 3 3 0;b .Lq1a;l .Lq14;mr 9 3;ci 7 1;bc ne .Lq1b;ar 9 3 8;b .LqR;l .Lq1b;ci 7 2;bc ne .LqR;sr 9 3 8;l .LqR;al 14 8 8 2;ar 14 14 14;ar 10 3 14;ar 11 9 14;l .Lq1a;ai 1 1 8;ai 2 2 2;mr 12 6;mz 14 19077 0;v-dup-gpr h8 20 14;mz 14 26149 0;v-dup-gpr h8 21 14;mz 14 6419 0;v-dup-gpr h8 22 14;mz 14 13320 0;v-dup-gpr h8 23 14;mz 14 282 0;v-dup-gpr h8 24 14;mz 14 51302 0;v-dup-gpr h8 25 14;mz 14 8708 0;v-dup-gpr h8 26 14;mz 14 47851 0;v-dup-gpr h8 2 14;mz 14 8 0;v-dup-gpr h8 27 14;ru 1325918195;l .Lq1c;ci 7 3;bc eq .Lq1d", __th_10)
    __th_12 = xa_r5a_fancy_ch(3, 9, 4, 5, None, __th_11)
    __th_13 = xa_r5a_fancy_ch(10, 11, 6, 7, None, __th_12)
    __th_14 = xa_sba_s("b .Lq1e;l .Lq1d;ai 14 3 1;ldr-d 4 14 0;ai 15 10 1;ldr-d 6 15 0;ru 1308899460;ru 1309030598;q5 5 4;q1 4 4;q5 7 6;q1 6 6;l .Lq1e;q7 0 2;q5 1 0;q1 0 0", __th_13)
    __th_15 = xa_r5a_vp8_yuv8_h8(0, 4, 6, None, __th_14)
    __th_16 = xa_r5a_vp8_yuv8_h8(1, 5, 7, True, __th_15)
    return xa_sba_s("ru 1285488688;ai 3 3 8;ai 9 9 8;ai 10 10 8;ai 11 11 8;si 12 12 16;nz 12 .Lq1c;mr 0 6;b .Lq9", __th_16)

# Emit inline AArch64 MSB-aligned SWAR big-endian 32-bit JPEG refill into (x24=bb_msb, x25=bc) from x22=src (x23=safe_end).
# Uses hoisted SWAR 0xFF constants x12=0x01010101, x13=0x80808080 and calls shared `.Lqm`. Clobbers x0, x1, x2, x6 (and x30 on slow path).
# local
def xa_r5a_jdec_refill_ex(pfx, send_off, acc):
    lok = (pfx + "_ok")
    lsl = (pfx + "_sl")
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
                                                                    (lambda __th_9: cons([sym("lbl"), lsl], __th_9))(cons([sym("b"), lok], __th_8))
                                                            )(xa_sba_s("mz 1 32 0;sr 1 1 25;lv 0 0 1;or 24 24 0;ai 25 25 32;ai 22 22 4", __th_7))
                                                    )(cons([sym("cbnz"), 6, lsl], __th_6))
                                            )(xa_sba_s("lw 0 22 0;ru 1522534400;mvn-r 6 0;sr 6 6 12;and-r 6 6 0;and-r 6 6 13", __th_5))
                                    )(cons([sym("bcond"), "hi", lsl], __th_4))
                            )(xa_sba_s("cr 22 23", __th_3))
                    )(cons([sym("bcond"), "hs", lok], __th_2))
            )(xa_sba_s("ci 25 29", __th_1))
    )(acc)
    a1 = (cons([sym("ldr-x"), 2, 31, send_off], a0) if (send_off >= 0) else xa_sba_s("mr 2 21", a0))
    __th_1 = a1
    __th_2 = xa_sba_s("bl .Lqm", __th_1)
    return cons([sym("lbl"), lok], __th_2)

# Emit inline 48-bit (6-byte) 64-bit-SWAR JPEG refill for `.Lq1f` (`x23 = send - 8`, `x12 = 0x0101..01`, `x13 = 0x8080..80`).
# Callers trigger at `bc <= 12` so `bc_new <= 60` (lossless 61-bit fixnum; 6B loaded via 8B `ldr x0`, strictly within `x22 <= send - 8`).
# local
def xa_r5a_jdec_refill_48_body(lsl, lok, acc):
    __th_1 = acc
    __th_2 = xa_sba_s("cr 22 23", __th_1)
    __th_3 = cons([sym("bcond"), "hi", lsl], __th_2)
    __th_4 = xa_sba_s("lx 0 22 0;ru 3670019072;ub 0 0 16 63;mvn-r 6 0;sr 6 6 12;and-r 6 6 0;and-r 6 6 13", __th_3)
    __th_5 = cons([sym("cbnz"), 6, lsl], __th_4)
    __th_6 = xa_sba_s("mz 1 16 0;sr 1 1 25;lv 0 0 1;or 24 24 0;ai 25 25 48;ai 22 22 6", __th_5)
    __th_7 = cons([sym("b"), lok], __th_6)
    __th_8 = cons([sym("lbl"), lsl], __th_7)
    return xa_sba_s("lx 2 31 536;bl .Lqm", __th_8)

# Emit inline 48-bit SWAR JPEG refill for `.Lq1f` (send_ptr at [sp+536], triggers when `bc <= 12` so `bc_new <= 60`).
# local
def xa_r5a_jdec_refill(pfx, acc):
    lok = (pfx + "_ok")
    lsl = (pfx + "_sl")
    __th_1 = acc
    __th_2 = xa_sba_s("ci 25 12", __th_1)
    __th_3 = cons([sym("bcond"), "hi", lok], __th_2)
    __th_4 = xa_r5a_jdec_refill_48_body(lsl, lok, __th_3)
    return cons([sym("lbl"), lok], __th_4)

# Emit inline 1..16-bit canonical JPEG Huffman slow decode from MSB-aligned x24 (tbl-off=0 for DC, 512 for AC).
# Refills when `bc < 16` (48-bit SWAR if `bc <= 12`, byte-wise `.Lqm` otherwise, preserving `bc <= 60`) and computes `slow_ptr` from `x21` + `[sp+624]`.
# local
def xa_r5a_jdec_slow(tbl_off, pfx, lgot, acc):
    llp = (pfx + "_lp")
    lnx = (pfx + "_nx")
    lok = (pfx + "_rok")
    lsl = (pfx + "_rsl")
    lcy = (pfx + "_cy")
    __th_1 = acc
    __th_2 = xa_sba_s("ci 25 16", __th_1)
    __th_3 = cons([sym("bcond"), "hs", lok], __th_2)
    __th_4 = xa_sba_s("ci 25 12", __th_3)
    __th_5 = cons([sym("bcond"), "hi", lsl], __th_4)
    __th_6 = xa_r5a_jdec_refill_48_body(lsl, lok, __th_5)
    __th_7 = cons([sym("lbl"), lok], __th_6)
    __th_8 = xa_sba_s("add-i12 11 21 4;lx 2 31 624", __th_7)
    __th_9 = cons([sym("cbz"), 2, lcy], __th_8)
    __th_10 = xa_sba_s("ai 11 11 1024", __th_9)
    __th_11 = cons([sym("lbl"), lcy], __th_10)
    __th_12 = cons([sym("add-i"), 11, 11, (512 + tbl_off)], __th_11)
    __th_13 = xa_sba_s("mz 6 1 0", __th_12)
    __th_14 = cons([sym("lbl"), llp], __th_13)
    __th_15 = xa_sba_s("ci 6 16;bc hi .Lq1;cr 6 25;bc hi .Lq1;si 2 6 1;al 2 11 2 2;lw 9 2 0;sb 9 9 0 31;neg-r 1 6;lsrv 0 24 1;cr 0 9", __th_14)
    __th_16 = cons([sym("bcond"), "ge", lnx], __th_15)
    __th_17 = xa_sba_s("lv 24 24 6;sr 25 25 6;lw 9 2 64;sb 9 9 0 31;ar 0 0 9;ci 0 0;bc lt .Lq1;ci 0 255;bc hi .Lq1;ar 0 11 0;lb 0 0 128", __th_16)
    __th_18 = cons([sym("b"), lgot], __th_17)
    __th_19 = cons([sym("lbl"), lnx], __th_18)
    __th_20 = xa_sba_s("ai 6 6 1", __th_19)
    return cons([sym("b"), llp], __th_20)

# Emit compact `bs == 1` (1/8 thumbnail) AC skip loop (`x16 = k - 64`) so full/1/2/1/4 AC hot path never checks `x14 == 1`.
# local
def xa_r5a_jdec_ac_skip1(acc):
    __th_1 = acc
    __th_2 = xa_sba_s("l .Lq6k", __th_1)
    __th_3 = xa_r5a_jdec_refill(".Lq6l", __th_2)
    __th_4 = xa_sba_s("ci 25 10;bc lo .Lq6m;ub 0 24 54 63;ldr-rw 0 10 0 1;ub 1 0 0 4;subs-r 25 25 1;bc lo .Lq1;lv 24 24 1;tbz 0 5 .Lq6n;ub 6 0 6 9;adds-r 16 16 6;bc ge .Lq1;b .Lq6o;l .Lq6m", __th_3)
    __th_5 = xa_r5a_jdec_slow(512, ".Lq6p", ".Lq6q", __th_4)
    __th_6 = xa_sba_s("l .Lq6n;cz 0 .Lq6m;ub 0 0 6 31;l .Lq6q;cz 0 .Lqp;ci 0 240;bc ne .Lq6r;adds-i 16 16 16;bc gt .Lq1;bc eq .Lqp;b .Lq6k;l .Lq6r;ub 9 0 0 3;cz 9 .Lq1;ci 9 11;bc hi .Lq1;ub 6 0 4 7;adds-r 16 16 6;bc ge .Lq1", __th_5)
    __th_7 = xa_r5a_jdec_refill(".Lq6s", __th_6)
    return xa_sba_s("cr 9 25;bc hi .Lq1;lv 24 24 9;sr 25 25 9;l .Lq6o;adds-i 16 16 1;bc lt .Lq6k;b .Lqp", __th_7)

# Emit AArch64 Baseline JPEG DC + AC Huffman decode into s16[64] at [x8+0..127] (entry: x14=bs, x15=qzz, x10=htab_dc).
# Sets x17=sparsity mask (bit 6=row>=4, bit 3=col>=4, bit 0=any AC stored), x27=dc0, x16=k-64; 26-insn hot AC loop with 48-bit refill.
# local
def xa_r5a_jdec_huff(acc):
    __th_1 = acc
    __th_2 = xa_sba_s("mz 17 0 0", __th_1)
    __th_3 = xa_r5a_jdec_refill(".Lq5r", __th_2)
    __th_4 = xa_sba_s("ci 25 10;bc lo .LqS;ub 0 24 54 63;ldr-rw 0 10 0 1;ub 1 0 0 4;subs-r 25 25 1;bc lo .Lq1;lv 24 24 1;tbz 0 5 .Lq1h;ub 0 0 10 31;si 0 0 2048;b .LqT;l .LqS", __th_3)
    __th_5 = xa_r5a_jdec_slow(0, ".Lq5s", ".Lq1i", __th_4)
    __th_6 = xa_sba_s("l .Lq1h;cz 0 .LqS;ub 0 0 6 31;l .Lq1i;ci 0 11;bc hi .Lq1;cz 0 .LqT;mr 9 0", __th_5)
    __th_7 = xa_r5a_jdec_refill(".Lq5t", __th_6)
    __th_8 = xa_sba_s("cr 9 25;bc hi .Lq1;neg-r 1 9;lsrv 0 24 1;mvn-r 2 24;lsrv 2 2 1;ci 24 0;csneg 0 0 2 \"lt\";lv 24 24 9;sr 25 25 9;l .LqT;lx 7 31 624;ai 11 31 592;al 11 11 7 3;lx 2 11 0;ar 0 0 2;sx 0 11 0;ldr-h 2 15 2;sb 2 2 0 15;mul 27 0 2;str-h 27 8 0;ai 15 15 256;movn 16 62 0;add-i12 10 10 1;ci 14 1;bc eq .Lq6k;l .LqU;ci 25 12;bc ls .Lq6f;l .Lq6g;ub 0 24 54 63;ldr-rw 0 10 0 1;ub 1 0 0 4;subs-r 25 25 1;bc lo .Lq1;lv 24 24 1;tbz 0 5 .Lq1k;ub 6 0 6 9;adds-r 16 16 6;bc ge .Lq1;ub 0 0 10 31;si 0 0 2048;l .Lq1l;ldr-rw 2 15 16 1;ub 6 2 0 15;sb 2 2 16 31;mul 0 0 2;ai 11 0 1024;ci 11 2047;bc hi .Lq1;str-rh 0 8 6 0;or 17 17 6;orr-bm 17 17 0 0;adds-i 16 16 1;bc lt .LqU;b .Lqp;l .Lq6f", __th_7)
    __th_9 = xa_r5a_jdec_refill_48_body(".Lq6i", ".Lq6g", __th_8)
    __th_10 = xa_sba_s("ci 25 10;bc hs .Lq6g;l .LqV", __th_9)
    __th_11 = xa_r5a_jdec_slow(512, ".Lq5v", ".Lq1m", __th_10)
    __th_12 = xa_sba_s("l .Lq1k;cz 0 .LqV;ub 0 0 6 31;l .Lq1m;cz 0 .Lqp;ci 0 240;bc ne .Lq1n;adds-i 16 16 16;bc gt .Lq1;bc eq .Lqp;b .LqU;l .Lq1n;ub 9 0 0 3;cz 9 .Lq1;ci 9 11;bc hi .Lq1;ub 6 0 4 7;adds-r 16 16 6;bc ge .Lq1", __th_11)
    __th_13 = xa_r5a_jdec_refill(".Lq5w", __th_12)
    __th_14 = xa_sba_s("cr 9 25;bc hi .Lq1;neg-r 1 9;lsrv 0 24 1;mvn-r 2 24;lsrv 2 2 1;ci 24 0;csneg 0 0 2 \"lt\";lv 24 24 9;sr 25 25 9;b .Lq1l", __th_13)
    __th_15 = xa_r5a_jdec_ac_skip1(__th_14)
    return xa_sba_s("l .Lqp", __th_15)

# Emit one NEON exact s4 4x4 scaled IDCT pass (IJG jidctred) from [sp+256] to [sp+0] (ncol_b=32 for Pass 1, 16 for Pass 2).
# local
def xa_r5a_idct4_pass_onto(acc, pfx, ncol_b, bias, shift):
    sshr_base = (1327498240 | al_wrap((al_wrap((32 - shift)) << 16)))
    lhead = (pfx + "_h")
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
                                                                            xa_sba_s("v-mla s4 18 6 28;a 20 16 18;s 22 16 18", __th_9)
                                                                    )(xa_r5a_dup_s4(28, -6270, __th_8))
                                                            )(xa_sba_s("m 18 2 28", __th_7))
                                                    )(xa_r5a_dup_s4(28, 15137, __th_6))
                                            )(xa_sba_s("m 16 0 28", __th_5))
                                    )(xa_r5a_dup_s4(28, 16384, __th_4))
                            )(xa_sba_s("ai 7 31 256;ar 7 7 6;lq 0 7 0;lq 1 7 32;lq 2 7 64;lq 3 7 96;lq 5 7 160;lq 6 7 192;lq 7 7 224", __th_3))
                    )(cons([sym("lbl"), lhead], __th_2))
            )(xa_sba_s("mz 6 0 0", __th_1))
    )(acc)
    a1 = xa_r5a_s4_dot4(a0, 24, 7, -1730, 5, 11893, 3, -17799, 1, 8697)
    a2 = xa_r5a_s4_dot4(a1, 25, 7, -4176, 5, -4926, 3, 7373, 1, 20995)
    a3 = (
        lambda b0:
            (lambda __th_1: xa_sba_s("q9 28 14;a 20 20 28;a 22 22 28", __th_1))(b0)
    )((
            cons([sym("movz"), 14, bias, 0], a2)
            if (bias <= 65535)
            else cons([sym("movz"), 14, (bias >> 16), 1], a2)
        ))
    __th_1 = a3
    __th_2 = xa_sba_s("ai 7 31 0;ar 7 7 6;a 0 20 25", __th_1)
    __th_3 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_2)
    __th_4 = xa_sba_s("sq 0 7 0;a 0 22 24", __th_3)
    __th_5 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_4)
    __th_6 = xa_sba_s("sq 0 7 32;s 0 22 24", __th_5)
    __th_7 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_6)
    __th_8 = xa_sba_s("sq 0 7 64;s 0 20 25", __th_7)
    __th_9 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_8)
    __th_10 = xa_sba_s("sq 0 7 96;ai 6 6 16", __th_9)
    __th_11 = cons([sym("cmp-i"), 6, ncol_b], __th_10)
    return cons([sym("bcond"), "lo", lhead], __th_11)

# Emit one NEON exact s4 2x2 scaled IDCT pass (IJG jidctred) from [sp+256] to [sp+0] (ncol_b=32 for Pass 1, 16 for Pass 2).
# local
def xa_r5a_idct2_pass_onto(acc, pfx, ncol_b, bias, shift):
    sshr_base = (1327498240 | al_wrap((al_wrap((32 - shift)) << 16)))
    lhead = (pfx + "_h")
    a0 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (lambda __th_5: xa_sba_s("m 20 0 28", __th_5))(xa_r5a_dup_s4(28, 32768, __th_4))
                            )(xa_sba_s("ai 7 31 256;ar 7 7 6;lq 0 7 0;lq 1 7 32;lq 3 7 96;lq 5 7 160;lq 7 7 224", __th_3))
                    )(cons([sym("lbl"), lhead], __th_2))
            )(xa_sba_s("mz 6 0 0", __th_1))
    )(acc)
    a1 = xa_r5a_s4_dot4(a0, 24, 7, -5906, 5, 6967, 3, -10426, 1, 29692)
    a2 = (
        lambda b0:
            (lambda __th_1: xa_sba_s("q9 28 14;a 20 20 28", __th_1))(b0)
    )((
            cons([sym("movz"), 14, bias, 0], a1)
            if (bias <= 65535)
            else cons([sym("movz"), 14, (bias >> 16), 1], a1)
        ))
    __th_1 = a2
    __th_2 = xa_sba_s("ai 7 31 0;ar 7 7 6;a 0 20 24", __th_1)
    __th_3 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_2)
    __th_4 = xa_sba_s("sq 0 7 0;s 0 20 24", __th_3)
    __th_5 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_4)
    __th_6 = xa_sba_s("sq 0 7 32;ai 6 6 16", __th_5)
    __th_7 = cons([sym("cmp-i"), 6, ncol_b], __th_6)
    return cons([sym("bcond"), "lo", lhead], __th_7)

# Emit AArch64 64-bit JPEG Huffman bit-packer `put64` (x0=bits, x1=nbits 1..27 -> x24=bb, x25=bc, x22=out_ptr).
# Uses SWAR 8-byte zero-0xFF fast path (`rev x0, x24` + 1x `str-x`), falling back to byte-stuffing on any 0xFF!
# local
def xa_r5a_jenc_put64(pfx, acc):
    lfl = (pfx + "_fl")
    lnf = (pfx + "_nf")
    lsl = (pfx + "_sl")
    llp = (pfx + "_lp")
    lff = (pfx + "_ff")
    __th_1 = acc
    __th_2 = xa_sba_s("ar 2 25 1;ci 2 64", __th_1)
    __th_3 = cons([sym("bcond"), "hs", lfl], __th_2)
    __th_4 = xa_sba_s("lv 24 24 1;or 24 24 0;mr 25 2", __th_3)
    __th_5 = cons([sym("b"), lnf], __th_4)
    __th_6 = cons([sym("lbl"), lfl], __th_5)
    __th_7 = xa_sba_s("si 2 2 64;mz 6 64 0;sr 6 6 25;lv 24 24 6;lsrv 6 0 2;or 24 24 6;ru 3670019840;mz 6 65535 0;movk 6 65535 1;movk 6 65535 2;movk 6 65535 3;eor-r 6 0 6;mz 7 257 0;movk 7 257 1;movk 7 257 2;movk 7 257 3;sr 6 6 7;and-r 6 6 0;mz 7 32896 0;movk 7 32896 1;movk 7 32896 2;movk 7 32896 3;and-r 6 6 7", __th_6)
    __th_8 = cons([sym("cbnz"), 6, lsl], __th_7)
    __th_9 = xa_sba_s("sx 0 22 0;ai 22 22 8", __th_8)
    __th_10 = cons([sym("b"), lff], __th_9)
    __th_11 = cons([sym("lbl"), lsl], __th_10)
    __th_12 = xa_sba_s("mz 6 8 0", __th_11)
    __th_13 = cons([sym("lbl"), llp], __th_12)
    __th_14 = xa_sba_s("ub 7 0 0 7;str-b 7 22 0;ai 22 22 1;ci 7 255", __th_13)
    __th_15 = cons([sym("bcond"), "ne", (pfx + "_n0")], __th_14)
    __th_16 = xa_sba_s("str-b 31 22 0;ai 22 22 1", __th_15)
    __th_17 = cons([sym("lbl"), (pfx + "_n0")], __th_16)
    __th_18 = xa_sba_s("ub 0 0 8 63;si 6 6 1", __th_17)
    __th_19 = cons([sym("cbnz"), 6, llp], __th_18)
    __th_20 = cons([sym("lbl"), lff], __th_19)
    __th_21 = xa_sba_s("mr 25 2", __th_20)
    __th_22 = cons([sym("cbz"), 2, (pfx + "_zr")], __th_21)
    __th_23 = xa_sba_s("mz 6 64 0;sr 6 6 2;lv 24 15 6;lsrv 24 24 6", __th_22)
    __th_24 = cons([sym("b"), lnf], __th_23)
    __th_25 = cons([sym("lbl"), (pfx + "_zr")], __th_24)
    __th_26 = xa_sba_s("mz 24 0 0", __th_25)
    return cons([sym("lbl"), lnf], __th_26)

# Emit AArch64 NEON 16x16 RGB24 -> Y420 into [sp+640..1023] (Y 256B + Cb 64B + Cr 64B) using ld3.16b!
# Emit direct DC+AC Huffman encoding from zigzag s16[64] at [sp+512..639] + 64-bit nz_mask in x27.
# local
def xa_r5a_jenc_huff(acc):
    a0 = (
        lambda __th_1:
            xa_sba_s("mz 0 0 0;ub 11 27 0 0;cz 11 .Lq1q;ldr-h 0 31 512;sb 0 0 0 15;l .Lq1q;lx 7 31 1064;ai 11 31 1072;al 11 11 7 3;lx 2 11 0;sx 0 11 0;sr 0 0 2;ai 6 0 1023;ci 6 2046;bc hi .Lq1r;add-i12 11 21 1;ai 11 11 2052;ldr-rw 2 11 6 1;ub 1 2 16 31;ub 2 2 0 15;b .Lq1s;l .Lq1r;ai 6 0 2047;ci 6 4094;bc hi .Lqn;mz 1 11 0;sb 6 0 63 63;ar 2 0 6;ub 2 2 0 10;l .Lq1s;mz 11 0 0;cz 7 .Lq1t;mz 11 16 0;l .Lq1t;ar 11 11 1;ai 6 21 1792;al 6 6 11 3;lw 0 6 0;lw 1 6 4;or 0 0 2;mr 15 0", __th_1)
    )(acc)
    a1 = xa_r5a_jenc_put64(".Lq5x", a0)
    a2 = (
        lambda __th_1:
            xa_sba_s("lx 7 31 1064;add-i12 10 21 3;ai 10 10 2048;cz 7 .Lq1u;ai 10 10 2048;l .Lq1u;add-i12 12 21 2;ai 12 12 2048;ub 27 27 1 63;mz 13 0 0;cz 27 .Lq1v;l .Lq1w;ru 3670016872;ru 3670020360;si 11 27 1;and-r 27 27 11;sr 9 8 13;ai 13 8 1;ai 11 31 514;al 11 11 8 1;ldr-h 14 11 0;sb 14 14 0 15;l .Lq1x;ci 9 16;bc lo .Lq1y;si 9 9 16;lw 0 10 1920;lw 1 10 1924;mr 15 0", __th_1)
    )(a1)
    a3 = xa_r5a_jenc_put64(".Lq5y", a2)
    a4 = (
        lambda __th_1:
            xa_sba_s("b .Lq1x;l .Lq1y;ai 6 14 1023;ci 6 2046;bc hi .Lqn;al 11 12 14 2;lw 2 11 0;ub 1 2 16 31;ub 2 2 0 15;orr-r-lsl 11 1 9 4;al 11 10 11 3;lw 0 11 0;lw 1 11 4;or 0 0 2;mr 15 0", __th_1)
    )(a3)
    a5 = xa_r5a_jenc_put64(".Lq5z", a4)
    a6 = (
        lambda __th_1:
            xa_sba_s("nz 27 .Lq1w;l .Lq1v;ci 13 63;bc ge .Lqq;lw 0 10 0;lw 1 10 4;mr 15 0", __th_1)
    )(a5)
    return xa_r5a_jenc_put64(".Lq5A", a6)

# Emit the AArch64 JPEG encoder epilogue: MCU loop advance, fast-mode bit-buffer drain, state storeback, and restore.
# local
def xa_r5a_jenc_row_epilogue(acc):
    __th_1 = acc
    __th_2 = xa_sba_s("l .Lqq;lx 5 31 1024;cz 5 .LqW;ci 5 4;bc eq .LqW;mz 0 3 0;ci 5 12;bc eq .LqX;ci 5 13;bc eq .LqX;mz 0 6 0;l .LqX;lx 7 31 1056;ai 7 7 1;sx 7 31 1056;cr 7 0;bc lo .Lq1z;l .LqW;ai 26 26 1;b .Lq1A;l .Lqn;mz 0 2 0;sw 0 19 24;l .LqY;lx 0 31 1048;nz 0 .Lq1B;l .LqZ;ci 25 8;bc lo .Lq1C;si 25 25 8;lsrv 0 24 25;ub 0 0 0 7;str-b 0 22 0;ai 22 22 1;ci 0 255;bc ne .LqZ;str-b 31 22 0;ai 22 22 1;b .LqZ;l .Lq1C;mz 0 1 0;lv 0 0 25;si 0 0 1;and-r 24 24 0;l .Lq1B;sr 22 22 19;sw 22 19 0;stur-x 24 19 12;sw 25 19 20;lx 0 31 1072;ai 0 0 2048;sw 0 19 28;lx 0 31 1080;ai 0 0 2048;sw 0 19 32;lx 0 31 1088;ai 0 0 2048;sw 0 19 36;sw 26 19 56;lx 19 31 1120;lx 20 31 1128;lx 21 31 1136;lx 22 31 1144;lx 23 31 1152;lx 24 31 1160;lx 25 31 1168;lx 26 31 1176;lx 27 31 1184", __th_1)
    __th_3 = xa_r5a_ldst_d8(sym("ldr-d"), 1200, 0, __th_2)
    return xa_sba_s("ai 31 31 1280;mz 0 1 0;b .Lq00", __th_3)

# NEON Up (16B/iter), bpp=1 tight loops, bpp in {2,3,4} Sub/Avg/FirstAvg/Paeth, plus flt 7/8/10/12/13/15 ARM64 kernels!
# local
def xa_r5a_png_unfilter_ir(lbl):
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
                                                                                                xa_sba_s("l .Lqc;mz 0 0 0;l .Lq4;sx 31 28 224;ret", __th_11)
                                                                                        )(xa_r5a_png_bpp1_onto(__th_10))
                                                                                )(xa_sba_s("mr 0 6;b .Lq4", __th_9))
                                                                        )(xa_r5a_png_st_px(".Lq5H", ".Lq5I", ".Lq1L", __th_8))
                                                                )(xa_sba_s("mr 0 6;b .Lq4;l .Lq1E;v-movi0 0;v-movi0 1;mz 6 0 0;l .Lq1L;q0 2 2;q0 3 3;q1 16 2;q1 17 3;v-sub h8 4 17 1;v-sub h8 5 0 1;v-add h8 6 4 5;r2 1314961408 4 4;r2 1314961408 5 5;r2 1314961408 6 6;v-smin h8 7 4 5;v-smin h8 7 7 6;v-cmeq h8 18 4 7;v-cmeq h8 19 5 7;v-bsl b16 19 17 1;v-bsl b16 18 0 19;v-add h8 18 16 18;r2 237053952 20 18;q1 0 20;v-mov 1 17;v-umov-s 12 20 0", __th_7))
                                                        )(xa_r5a_png_st_px(".Lq5F", ".Lq5G", ".Lq1K", __th_6))
                                                )(xa_sba_s("mr 0 6;b .Lq4;l .Lq1G;v-movi0 0;v-movi0 2;mz 6 0 0;l .Lq1K;q0 1 2;p2 0 0 2;v-add b16 0 0 1;v-umov-s 12 0 0", __th_5))
                                        )(xa_r5a_png_st_px(".Lq5D", ".Lq5E", ".Lq1J", __th_4))
                                )(xa_sba_s("mr 0 6;b .Lq4;l .Lq1F;v-movi0 0;mz 6 0 0;l .Lq1J;q0 1 2;q0 2 3;p2 0 0 2;v-add b16 0 0 1;v-umov-s 12 0 0", __th_3))
                        )(xa_r5a_png_st_px(".Lq5B", ".Lq5C", ".Lq1I", __th_2))
                )(xa_sba_s("ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 0 2;bc eq .Lq1D;ci 5 1;bc eq .Lq0m;ci 4 4;bc lo .Lqc;ci 5 2;bc eq .Lq01;ci 5 3;bc eq .Lq01;ci 5 4;bc ne .Lqc;l .Lq01;ci 0 4;bc eq .Lq1E;ci 0 1;bc eq .Lq02;ci 0 6;bc eq .Lq02;ci 0 3;bc eq .Lq1F;ci 0 5;bc eq .Lq1G;b .Lqc;l .Lq1D;ci 4 16;bc lo .Lqc;ub 6 4 4 63;ub 6 6 60 59;mr 0 6;l .Lq1H;q7 0 2;q7 1 3;v-add b16 0 0 1;qa 0 1;si 6 6 16;nz 6 .Lq1H;b .Lq4;l .Lq02;v-movi0 0;mz 6 0 0;l .Lq1I;q0 1 2;v-add b16 0 0 1;v-umov-s 12 0 0", __th_1))
        )([[sym("lbl"), lbl]])
    )

# Split per-codec AArch64 NEON R5 leaves so single-codec mobile `.so`/`.dylib` builds only link their own NEON kernels.
# local
def xa_r5a_media_ext_ir(lbl):
    return reverse(
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_sba_s("l .Lq1M;mz 0 0 0;l .Lqk;sx 31 28 224;ret", __th_3)
                        )(xa_r5a_png_ext_onto(__th_2))
                )(xa_sba_s("ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 0 12;bc eq .Lq0H;ci 0 7;bc eq .Lq0y;ci 0 8;bc eq .Lq0E;b .Lq1M", __th_1))
        )([[sym("lbl"), lbl]])
    )

# local
def xa_r5a_inflate_ir(lbl):
    return reverse(
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (lambda __th_3: xa_sba_s("l .Lq10;sx 31 28 224;ret", __th_3))(xa_r5a_inflate_onto(__th_2))
                )(xa_sba_s("ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3", __th_1))
        )([[sym("lbl"), lbl]])
    )

# Emit NEON VP8L remaining serial modes 5, 6, 10 (uhadd) and 12, 13 (uxtl + sqxtun exact clamp).
# local
def xa_r5a_vp8l_ext_onto(acc):
    __th_1 = acc
    return xa_sba_s("l .Lq1N;mr 0 3;si 8 1 4;q0 0 8;l .Lq1O;ai 8 2 8;q0 1 8;ai 8 2 4;q0 2 8;q0 3 1;p2 0 0 1;p2 0 0 2;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq1O;b .Lq3;l .Lq1P;mr 0 3;si 8 1 4;q0 0 8;l .Lq1Q;q0 1 2;q0 3 1;p2 0 0 1;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq1Q;b .Lq3;l .Lq1R;mr 0 3;si 8 1 4;q0 0 8;l .Lq1S;q0 1 2;ai 8 2 4;q0 2 8;ai 8 2 8;q0 4 8;q0 3 1;p2 0 0 1;p2 2 2 4;p2 0 0 2;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq1S;b .Lq3;l .Lq1T;mr 0 3;si 8 1 4;q0 0 8;l .Lq1U;q0 1 2;ai 8 2 4;q0 2 8;q0 3 1;q1 0 0;q1 1 1;q1 2 2;v-add h8 0 0 2;v-sub h8 0 0 1;q2 0 0;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq1U;b .Lq3;l .Lq1V;mr 0 3;si 8 1 4;q0 0 8;l .Lq1W;q0 1 2;ai 8 2 4;q0 2 8;q0 3 1;p2 0 0 2;q1 0 0;q1 1 1;v-sub h8 4 0 1;v-ushr h8 5 4 15;v-add h8 4 4 5;v-sshr h8 4 4 1;v-add h8 0 0 4;q2 0 0;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq1W;b .Lq3", __th_1)

# Emit `rt_r5_vp8l_xform_hw(x0=opm, x1=dp, x2=pp, x3=px) -> x0=done`.
# NEON op 0 (SubtractGreen), parallel ops 2/3/4/8/9 (4px/iter), and ALL serial ops 1,5,6,7,10,11,12,13.
# local
def xa_r5a_vp8l_xform_ir(lbl):
    a0 = (lambda __th_1: xa_sba_s("si 31 31 16", __th_1))([[sym("lbl"), lbl]])
    return reverse(
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_sba_s("l .Lqi;mz 0 0 0;l .Lq3;ai 31 31 16;sx 31 28 224;ret", __th_3)
                        )(xa_r5a_vp8l_ext_onto(__th_2))
                )(xa_sba_s("ub 0 0 0 7;ci 0 0;bc eq .Lq1X;ci 0 14;bc eq .Lq1Y;ci 0 11;bc eq .Lq1Z;ci 0 1;bc eq .Lq20;ci 0 7;bc eq .Lq21;ci 0 5;bc eq .Lq1N;ci 0 6;bc eq .Lq1P;ci 0 10;bc eq .Lq1R;ci 0 12;bc eq .Lq1T;ci 0 13;bc eq .Lq1V;ci 0 2;bc eq .Lq22;ci 0 3;bc eq .Lq23;ci 0 4;bc eq .Lqr;ci 0 8;bc eq .Lq03;ci 0 9;bc eq .Lq24;b .Lqi;l .Lq22;ai 2 2 4;b .Lqr;l .Lq23;ai 2 2 8;b .Lqr;l .Lq24;ai 2 2 4;b .Lq03;l .Lq1X;ci 3 4;bc lo .Lqi;mz 5 65281 0;movk 5 65281 1;movk 5 65285 2;movk 5 65285 3;mz 6 65289 0;movk 6 65289 1;movk 6 65293 2;movk 6 65293 3;sx 5 31 0;sx 6 31 8;lq 2 31 0;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lq25;lq 0 1 0;r3 1308622848 1 0 2;v-add b16 0 0 1;qa 0 1;si 7 7 4;nz 7 .Lq25;b .Lq3;l .Lq1Y;ci 3 4;bc lo .Lqi;lb 5 2 0;sb 5 5 0 7;ub 5 5 0 15;q9 3 5;lb 5 2 1;sb 5 5 0 7;ub 5 5 0 15;q9 4 5;lb 5 2 2;sb 5 5 0 7;ub 5 5 0 15;q9 5 5;mz 5 255 1;q9 6 5;mz 5 255 0;q9 7 5;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lq26;lq 0 1 0;r2 1326973952 1 0;p1 2 1 3;r2 1327170560 2 2;r2 1328567296 2 2;r3 1310727168 2 2 6;v-add b16 0 0 2;p1 1 1 4;r2 1327170560 1 1;r2 1326994432 2 0;r2 1326973952 2 2;r2 1865417728 2 2;p1 2 2 5;r2 1327170560 2 2;r3 1314948096 1 1 2;r3 1310727168 1 1 7;v-add b16 0 0 1;qa 0 1;si 7 7 4;nz 7 .Lq26;b .Lq3;l .Lqr;ci 3 4;bc lo .Lqi;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lq27;lq 0 1 0;q7 1 2;v-add b16 0 0 1;qa 0 1;si 7 7 4;nz 7 .Lq27;b .Lq3;l .Lq03;ci 3 4;bc lo .Lqi;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lq28;lq 0 1 0;lq 1 2 0;ldur-q 2 2 4;p2 1 1 2;v-add b16 0 0 1;qa 0 1;ai 2 2 16;si 7 7 4;nz 7 .Lq28;b .Lq3;l .Lq1Z;mr 0 3;si 8 1 4;q0 0 8;l .Lq29;q0 1 2;ai 8 2 4;q0 2 8;q0 3 1;p3 4 2 1;r2 774912000 4 4;v-umov-s 9 4 0;p3 5 0 1;r2 774912000 5 5;v-umov-s 10 5 0;cr 9 10;bc lo .Lq2a;v-mov 0 2;l .Lq2a;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq29;b .Lq3;l .Lq20;mr 0 3;si 8 1 4;q0 0 8;l .Lq2b;q0 1 1;v-add b16 0 0 1;qd 0 1;ai 1 1 4;si 3 3 1;nz 3 .Lq2b;b .Lq3;l .Lq21;mr 0 3;si 8 1 4;q0 0 8;l .Lq2c;ai 8 2 4;q0 1 8;q0 2 1;p2 0 0 1;v-add b16 0 0 2;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq2c;b .Lq3", __th_1))
        )(a0)
    )

# Emit `rt_r5_idct8x8_hw(x0=dp, x1=stride4, x2=cp, x3=mode) -> x0=1` (or `x0=0` if any |c| > 1023).
# Uses 4-col NEON v-mul/v-mla in s4 (zero 16-bit pre-adds!) with exact Loeffler dot-product matrix.
# local
def xa_r5a_idct8x8_ir(lbl):
    a0 = (
        lambda __th_1:
            xa_sba_s("si 31 31 512;ai 4 31 256;mr 5 2;mz 6 64 0;mz 8 0 0;l .Lq2d;lx 7 5 0;ai 9 7 1024;or 8 8 9;sw 7 4 0;ai 5 5 8;ai 4 4 4;si 6 6 1;nz 6 .Lq2d;ub 8 8 11 63;nz 8 .Lq2e", __th_1)
    )([[sym("lbl"), lbl]])
    a1 = xa_r5a_idct_pass_onto(a0, ".Lq5J", 256, 0, 1024, 11)
    a2 = (
        lambda __th_1:
            xa_sba_s("mz 6 0 0;l .Lq2f;ub 7 6 3 5;ub 8 6 0 2;ub 9 6 62 61;ai 10 31 0;ar 10 10 9;lw 11 10 0;ub 12 8 61 60;ar 12 12 7;ub 12 12 62 61;ai 10 31 256;ar 10 10 12;sw 11 10 0;ai 6 6 1;ci 6 64;bc lo .Lq2f", __th_1)
    )(a1)
    a3 = xa_r5a_idct_pass_onto(a2, ".Lq5K", 256, 0, 131072, 18)
    return reverse(
        (
            lambda __th_1:
                xa_sba_s("ub 1 1 62 61;mz 6 0 0;l .Lq2g;mz 7 0 0;l .Lq2h;ub 8 7 61 60;ar 8 8 6;ub 8 8 62 61;ai 9 31 0;ar 9 9 8;lw 10 9 0;sb 10 10 0 31;ai 10 10 128;ci 10 0;bc ge .Lq2i;mz 10 0 0;l .Lq2i;ci 10 255;bc le .Lq2j;mz 10 255 0;l .Lq2j;ar 11 0 7;str-b 10 11 0;ai 7 7 1;ci 7 8;bc lo .Lq2h;ar 0 0 1;ai 6 6 1;ci 6 8;bc lo .Lq2g;mz 0 1 0;b .Lq2k;l .Lq2e;mz 0 0 0;l .Lq2k;ai 31 31 512;sx 31 28 224;ret", __th_1)
        )(a3)
    )

# Helper: load signed 16-bit immediate c into GPR x14 and broadcast to NEON v28.4s.
# local
def xa_r5a_dup_s4(vreg, c, acc):
    a0 = (
        cons([sym("movz"), 14, c, 0], acc)
        if (c >= 0)
        else cons([sym("movn"), 14, ((0 - c) - 1), 0], acc)
    )
    return cons(xa_r4a_r2(1308888064, vreg, 14), a0)

# Helper: compute 4-term s4 dot product dst = c0*r0 + c1*r1 + c2*r2 + c3*r3 (uses v28, x14).
# local
def xa_r5a_s4_dot4(acc, dst, r0, c0, r1, c1, r2, c2, r3, c3):
    __th_1 = acc
    __th_2 = xa_r5a_dup_s4(28, c0, __th_1)
    __th_3 = cons([sym("v-mul"), sym("s4"), dst, r0, 28], __th_2)
    __th_4 = xa_r5a_dup_s4(28, c1, __th_3)
    __th_5 = cons([sym("v-mla"), sym("s4"), dst, r1, 28], __th_4)
    __th_6 = xa_r5a_dup_s4(28, c2, __th_5)
    __th_7 = cons([sym("v-mla"), sym("s4"), dst, r2, 28], __th_6)
    __th_8 = xa_r5a_dup_s4(28, c3, __th_7)
    return cons([sym("v-mla"), sym("s4"), dst, r3, 28], __th_8)

# Emit one NEON 8-col (2 x 4-col) exact s4 IDCT pass from [sp+in-off] to [sp+out-off] with (bias, shift).
# Uses ARMv8 sshr.4s (0x4F200400 | (32-shift)<<16) for exact arithmetic right shift!
# local
def xa_r5a_idct_pass_onto(acc, pfx, in_off, out_off, bias, shift):
    sshr_base = (1327498240 | al_wrap((al_wrap((32 - shift)) << 16)))
    lhead = (pfx + "_h")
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
                                                                                                    xa_sba_s("v-mla s4 19 2 28;a 20 16 19;s 21 16 19;a 22 17 18;s 23 17 18", __th_12)
                                                                                            )(xa_r5a_dup_s4(28, 10703, __th_11))
                                                                                    )(xa_sba_s("v-mla s4 18 6 28", __th_10))
                                                                            )(xa_r5a_dup_s4(28, -10704, __th_9))
                                                                    )(xa_sba_s("m 18 2 28;m 19 6 28", __th_8))
                                                            )(xa_r5a_dup_s4(28, 4433, __th_7))
                                                    )(xa_sba_s("m 16 16 28;m 17 17 28", __th_6))
                                            )(xa_r5a_dup_s4(28, 8192, __th_5))
                                    )(xa_sba_s("ar 7 7 6;lq 0 7 0;lq 1 7 32;lq 2 7 64;lq 3 7 96;lq 4 7 128;lq 5 7 160;lq 6 7 192;lq 7 7 224;a 16 0 4;s 17 0 4", __th_4))
                            )(cons([sym("add-i"), 7, 31, in_off], __th_3))
                    )(cons([sym("lbl"), lhead], __th_2))
            )(xa_sba_s("mz 6 0 0", __th_1))
    )(acc)
    a1 = xa_r5a_s4_dot4(a0, 24, 7, -11363, 5, 9633, 3, -6436, 1, 2260)
    a2 = xa_r5a_s4_dot4(a1, 25, 7, 9633, 5, 2261, 3, -11362, 1, 6437)
    a3 = xa_r5a_s4_dot4(a2, 26, 7, -6436, 5, -11362, 3, -2259, 1, 9633)
    a4 = xa_r5a_s4_dot4(a3, 27, 7, 2260, 5, 6437, 3, 9633, 1, 11363)
    a5 = (
        lambda b0:
            (lambda __th_1: xa_sba_s("q9 28 14;a 20 20 28;a 21 21 28;a 22 22 28;a 23 23 28", __th_1))(b0)
    )((
            cons([sym("movz"), 14, bias, 0], a4)
            if (bias <= 65535)
            else cons([sym("movz"), 14, (bias >> 16), 1], a4)
        ))
    __th_1 = a5
    __th_2 = cons([sym("add-i"), 7, 31, out_off], __th_1)
    __th_3 = xa_sba_s("ar 7 7 6;a 0 20 27", __th_2)
    __th_4 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_3)
    __th_5 = xa_sba_s("sq 0 7 0;s 0 20 27", __th_4)
    __th_6 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_5)
    __th_7 = xa_sba_s("sq 0 7 224;a 0 22 26", __th_6)
    __th_8 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_7)
    __th_9 = xa_sba_s("sq 0 7 32;s 0 22 26", __th_8)
    __th_10 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_9)
    __th_11 = xa_sba_s("sq 0 7 192;a 0 23 25", __th_10)
    __th_12 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_11)
    __th_13 = xa_sba_s("sq 0 7 64;s 0 23 25", __th_12)
    __th_14 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_13)
    __th_15 = xa_sba_s("sq 0 7 160;a 0 21 24", __th_14)
    __th_16 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_15)
    __th_17 = xa_sba_s("sq 0 7 96;s 0 21 24", __th_16)
    __th_18 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_17)
    __th_19 = xa_sba_s("sq 0 7 128;ai 6 6 16;ci 6 32", __th_18)
    return cons([sym("bcond"), "lo", lhead], __th_19)

# Emit one NEON 8-col hoisted-s4 FDCT pass using pre-hoisted constants v8..v15, v29..v31 (zero per-block dup-s4!).
# local
def xa_r5a_fdct_hoisted_onto(acc, pfx, in_off, out_off, p2):
    bias = (16384 if al_truthy(p2) else 1024)
    sh = (15 if al_truthy(p2) else 11)
    sshr_ac = (1327498240 | al_wrap((al_wrap((32 - sh)) << 16)))
    sshr_2 = (1327498240 | al_wrap((30 << 16)))
    shl_2 = (1327518720 | al_wrap((2 << 16)))
    lhead = (pfx + "_h")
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
                                                            xa_sba_s("ar 7 7 6;a 4 0 2;s 5 0 2", __th_7)
                                                    )(cons([sym("add-i"), 7, 31, out_off], __th_6))
                                            )(xa_sba_s("ar 7 7 6;lq 0 7 0;lq 1 7 32;lq 2 7 64;lq 3 7 96;lq 4 7 128;lq 5 7 160;lq 6 7 192;lq 7 7 224;a 16 0 7;s 20 0 7;a 17 1 6;s 21 1 6;a 18 2 5;s 22 2 5;a 19 3 4;s 23 3 4;a 0 16 19;s 1 16 19;a 2 17 18;s 3 17 18", __th_5))
                                    )(cons([sym("add-i"), 7, 31, in_off], __th_4))
                            )(cons([sym("lbl"), lhead], __th_3))
                    )(xa_sba_s("mz 6 0 0", __th_2))
            )(xa_r5a_dup_s4(28, bias, __th_1))
    )(acc)
    a1 = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (lambda __th_4: cons(xa_r4a_r2(sshr_2, 5, 5), __th_4))(cons(xa_r4a_r2(sshr_2, 4, 4), __th_3))
                        )(xa_sba_s("a 4 4 27;a 5 5 27", __th_2))
                )(xa_r5a_dup_s4(27, 2, __th_1))
        )(a0)
        if al_truthy(p2)
        else (
            lambda __th_1:
                (lambda __th_2: cons(xa_r4a_r2(shl_2, 5, 5), __th_2))(cons(xa_r4a_r2(shl_2, 4, 4), __th_1))
        )(a0)
    )
    __th_1 = a1
    __th_2 = xa_sba_s("sq 4 7 0;sq 5 7 128;m 4 3 8;v-mla s4 4 1 10;a 4 4 28;m 5 1 8;v-mla s4 5 3 9;a 5 5 28", __th_1)
    __th_3 = cons(xa_r4a_r2(sshr_ac, 4, 4), __th_2)
    __th_4 = cons(xa_r4a_r2(sshr_ac, 5, 5), __th_3)
    __th_5 = xa_sba_s("sq 4 7 64;sq 5 7 192;m 24 23 11;v-mla s4 24 22 12;v-mla s4 24 21 13;v-mla s4 24 20 14;a 24 24 28;m 25 23 12;v-mla s4 25 22 15;v-mla s4 25 21 29;v-mla s4 25 20 30;a 25 25 28;m 26 23 13;v-mla s4 26 22 29;v-mla s4 26 21 31;v-mla s4 26 20 12;a 26 26 28;m 27 23 14;v-mla s4 27 22 30;v-mla s4 27 21 12;r3 1856017408 27 20 11;a 27 27 28", __th_4)
    __th_6 = cons(xa_r4a_r2(sshr_ac, 24, 24), __th_5)
    __th_7 = xa_sba_s("sq 24 7 224", __th_6)
    __th_8 = cons(xa_r4a_r2(sshr_ac, 25, 25), __th_7)
    __th_9 = xa_sba_s("sq 25 7 160", __th_8)
    __th_10 = cons(xa_r4a_r2(sshr_ac, 26, 26), __th_9)
    __th_11 = xa_sba_s("sq 26 7 96", __th_10)
    __th_12 = cons(xa_r4a_r2(sshr_ac, 27, 27), __th_11)
    __th_13 = xa_sba_s("sq 27 7 32;ai 6 6 16;ci 6 32", __th_12)
    return cons([sym("bcond"), "lo", lhead], __th_13)

# Emit `rt_r5_fdct8x8_hw(x0=wsp, x1=coff, x2=sp, x3=stride, x4=qp, x5=rtab) -> x0=1` (hoisted s4 FDCT, zero divides).
# local
def xa_r5a_fdct8x8_ir(lbl):
    a0 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    xa_sba_s("mz 6 0 0;l .Lq2l;mz 7 0 0;l .Lq2m;ar 8 2 7;lb 9 8 0;si 9 9 128;ub 10 7 61 60;ar 10 10 6;ub 10 10 62 61;ai 11 31 256;ar 11 11 10;sw 9 11 0;ai 7 7 1;ci 7 8;bc lo .Lq2m;ar 2 2 3;ai 6 6 1;ci 6 8;bc lo .Lq2l", __th_4)
                            )(xa_r5a_idct8_load_k(__th_3))
                    )(xa_r5a_ldst_d8(sym("str-d"), 512, 0, __th_2))
            )(xa_sba_s("si 31 31 576", __th_1))
    )([[sym("lbl"), lbl]])
    a1 = xa_r5a_fdct_hoisted_onto(a0, ".Lq5L", 256, 0, None)
    a2 = (
        lambda __th_1:
            xa_sba_s("mz 6 0 0;l .Lq2n;ub 7 6 3 5;ub 8 6 0 2;ub 9 6 62 61;ai 10 31 0;ar 10 10 9;lw 11 10 0;ub 12 8 61 60;ar 12 12 7;ub 12 12 62 61;ai 10 31 256;ar 10 10 12;sw 11 10 0;ai 6 6 1;ci 6 64;bc lo .Lq2n", __th_1)
    )(a1)
    a3 = xa_r5a_fdct_hoisted_onto(a2, ".Lq5M", 256, 0, True)
    return reverse(
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_sba_s("ai 31 31 576;mz 0 1 0;sx 31 28 224;ret", __th_3)
                        )(xa_r5a_ldst_d8(sym("ldr-d"), 512, 0, __th_2))
                )(xa_sba_s("ub 1 1 61 60;ar 1 0 1;mz 6 0 0;mz 15 0 0;l .Lq2o;ub 7 6 62 61;ai 8 31 0;ar 8 8 7;lw 9 8 0;sb 9 9 0 31;ub 7 6 61 60;ar 8 4 7;lx 10 8 0;mz 11 0 0;ci 9 0;bc ge .Lq2p;sr 9 31 9;mz 11 1 0;l .Lq2p;ub 12 10 62 61;ar 9 9 12;ub 9 9 3 63;ar 12 5 12;lw 12 12 0;mul 9 9 12;ub 9 9 24 63;cz 11 .Lq2q;sr 9 31 9;l .Lq2q;ub 12 6 3 5;ub 13 6 0 2;ar 14 12 13;ci 14 7;bc gt .Lq2r;ai 7 14 1;mul 7 14 7;ub 7 7 1 63;ub 10 14 0 0;nz 10 .Lq2s;ar 7 7 13;b .Lqs;l .Lq2s;ar 7 7 12;b .Lqs;l .Lq2r;mz 7 14 0;sr 7 7 14;ai 8 7 1;ai 10 7 2;mul 8 8 10;ub 8 8 1 63;mz 7 64 0;sr 7 7 8;si 10 14 7;ub 8 14 0 0;nz 8 .Lq2t;sr 13 13 10;ar 7 7 13;b .Lqs;l .Lq2t;sr 12 12 10;ar 7 7 12;l .Lqs;ub 8 7 61 60;ar 8 1 8;sx 9 8 0;cz 9 .Lq04;cr 7 15;bc le .Lq04;mr 15 7;l .Lq04;ai 6 6 1;ci 6 64;bc lo .Lq2o;sx 15 0 0", __th_1))
        )(a3)
    )

# Helper: apply signed saturating delta d (v20) to u8 vector reg r (via XOR 0x80 with v29): add when add-p, else sub.
# local
def xa_r5a_lpf_apply(r, d, add_p, acc):
    __th_1 = acc
    __th_2 = cons([sym("v-eor"), sym("b16"), r, r, 29], __th_1)
    __th_3 = cons(xa_r4a_r3((1310723072 if al_truthy(add_p) else 1310731264), r, r, d), __th_2)
    return cons([sym("v-eor"), sym("b16"), r, r, 29], __th_3)

# Helper: compute MB filter delta v20 = sqxtn/2(sshr.8h(a_nh_lo/hi (v18/v19) * fac + 63 (v21), 7)).
# local
def xa_r5a_lpf_mb_delta(fac, acc):
    __th_1 = acc
    __th_2 = cons([sym("movz"), 14, fac, 0], __th_1)
    return xa_sba_s("q3 28 14;p1 20 18 28;p1 28 19 28;v-add h8 20 20 21;v-add h8 28 28 21;r2 1327039488 20 20;r2 1327039488 28 28;r2 237062144 20 20;r2 1310803968 20 28", __th_2)

# Helper: transpose 8x8 u8 in v0..v7 in-place (uses v16..v23; leaves rows 0..7 in v0..v7 low 64 bits).
# local
def xa_r5a_lpf_tr8x8(acc):
    __th_1 = acc
    return xa_sba_s("r3 1308633088 16 0 1;r3 1308649472 17 0 1;r3 1308633088 18 2 3;r3 1308649472 19 2 3;r3 1308633088 20 4 5;r3 1308649472 21 4 5;r3 1308633088 22 6 7;r3 1308649472 23 6 7;r3 1312827392 0 16 18;r3 1312843776 2 16 18;r3 1312827392 1 17 19;r3 1312843776 3 17 19;r3 1312827392 4 20 22;r3 1312843776 6 20 22;r3 1312827392 5 21 23;r3 1312843776 7 21 23;p4 16 0 4;p5 20 0 4;p4 17 1 5;p5 21 1 5;p4 18 2 6;p5 22 2 6;p4 19 3 7;p5 23 3 7;v-mov 0 16;v-mov 1 17;v-mov 2 18;v-mov 3 19;v-mov 4 20;v-mov 5 21;v-mov 6 22;v-mov 7 23", __th_1)

# Helper: zero upper 8 bytes of v25 (fmask) unconditionally when eight-only, else when x4 != 16.
# local
def xa_r5a_lpf_mask8(eight_only, l8, acc):
    if al_truthy(eight_only):
        return cons(xa_r4a_r3(1321216000, 25, 25, 30), acc)
    else:
        __th_1 = acc
        __th_2 = xa_sba_s("ci 4 16", __th_1)
        __th_3 = cons([sym("bcond"), "eq", l8], __th_2)
        __th_4 = xa_sba_s("r3 1321216000 25 25 30", __th_3)
        return cons([sym("lbl"), l8], __th_4)

# Core NEON RFC 6386 VP8 normal filter on 16 (or 8) parallel lanes in v0..v7 (p3..q3).
# Inputs: x5=lim, x6=thresh2, x8=hev, x10=is_mb, x4=cnt. Sets x12=nonhev_any; jumps to lskip if fmask==0.
# local
def xa_r5a_lpf_core(pfx, lskip, eight_only, acc):
    l8 = (pfx + "_8")
    lin = (pfx + "_in")
    ldone = (pfx + "_dn")
    __th_1 = acc
    __th_2 = xa_sba_s("v-movi0 30;mz 14 128 0;q8 29 14;p3 16 2 3;p3 17 4 5;r3 1847616512 18 16 17;q8 28 8;r3 1847602176 24 18 28;v-cmeq b16 24 24 30;v-cmeq b16 28 30 30;e 24 24 28;p3 16 1 2;r3 1847616512 18 18 16;p3 16 5 6;r3 1847616512 18 18 16;p3 16 0 1;r3 1847616512 18 18 16;p3 16 6 7;r3 1847616512 18 18 16;q8 28 5;r3 1847602176 25 18 28;v-cmeq b16 25 25 30;p3 16 3 4;p3 17 2 5;ai 14 6 1;q3 28 14;q1 18 16;q1 19 17;r2 1326601216 18 18;v-add h8 18 18 19;r3 1314927616 20 28 18;q5 18 16;q5 19 17;r2 1326601216 18 18;v-add h8 18 18 19;r3 1314927616 21 28 18;r2 237062144 26 20;r2 1310803968 26 21;n 25 25 26", __th_1)
    __th_3 = xa_r5a_lpf_mask8(eight_only, l8, __th_2)
    __th_4 = xa_sba_s("r2 1848682496 28 25;v-umov-s 14 28 0", __th_3)
    __th_5 = cons([sym("cbz"), 14, lskip], __th_4)
    __th_6 = xa_sba_s("r3 1314921472 26 25 24;r2 1848682496 28 26;v-umov-s 12 28 0;e 18 2 29;e 19 5 29;r3 1310731264 20 18 19;r2 252224512 18 20;r2 1325966336 19 20;mz 14 3 0;q3 28 14;q1 16 4;q1 20 3;v-sub h8 16 16 20;p1 16 16 28;q5 17 4;q5 20 3;v-sub h8 17 17 20;p1 17 17 28;v-add h8 18 18 16;v-add h8 19 19 17;r2 237062144 27 18;r2 1310803968 27 19;n 27 27 25;mz 14 4 0;q8 28 14;r3 1310723072 22 27 28;r2 1326253056 22 22;mz 14 3 0;q8 28 14;r3 1310723072 23 27 28;r2 1326253056 23 23", __th_5)
    __th_7 = cons([sym("cbz"), 10, lin], __th_6)
    __th_8 = xa_sba_s("r3 1314921472 26 27 24;r2 252224512 18 26;r2 1325966336 19 26;mz 14 63 0;q3 21 14", __th_7)
    __th_9 = xa_r5a_lpf_mb_delta(27, __th_8)
    __th_10 = xa_sba_s("v-mov 28 24;v-bsl b16 28 23 20", __th_9)
    __th_11 = xa_r5a_lpf_apply(3, 28, True, __th_10)
    __th_12 = xa_sba_s("v-mov 28 24;v-bsl b16 28 22 20", __th_11)
    __th_13 = xa_r5a_lpf_apply(4, 28, None, __th_12)
    __th_14 = cons([sym("cbz"), 12, ldone], __th_13)
    __th_15 = xa_r5a_lpf_mb_delta(18, __th_14)
    __th_16 = xa_r5a_lpf_apply(2, 20, True, __th_15)
    __th_17 = xa_r5a_lpf_apply(5, 20, None, __th_16)
    __th_18 = xa_r5a_lpf_mb_delta(9, __th_17)
    __th_19 = xa_r5a_lpf_apply(1, 20, True, __th_18)
    __th_20 = xa_r5a_lpf_apply(6, 20, None, __th_19)
    __th_21 = cons([sym("b"), ldone], __th_20)
    __th_22 = cons([sym("lbl"), lin], __th_21)
    __th_23 = xa_sba_s("r2 237062144 27 16;r2 1310803968 27 17;n 27 27 26;mz 14 4 0;q8 28 14;r3 1310723072 20 27 28;r2 1326253056 20 20;mz 14 3 0;q8 28 14;r3 1310723072 21 27 28;r2 1326253056 21 21;v-mov 28 24;v-bsl b16 28 23 21", __th_22)
    __th_24 = xa_r5a_lpf_apply(3, 28, True, __th_23)
    __th_25 = xa_sba_s("v-mov 28 24;v-bsl b16 28 22 20", __th_24)
    __th_26 = xa_r5a_lpf_apply(4, 28, None, __th_25)
    __th_27 = cons([sym("cbz"), 12, ldone], __th_26)
    __th_28 = xa_sba_s("mz 14 1 0;q3 28 14;r2 252224512 18 20;r2 1325966336 19 20;v-add h8 18 18 28;v-add h8 19 19 28;r2 1327432704 18 18;r2 1327432704 19 19;r2 237062144 20 18;r2 1310803968 20 19", __th_27)
    __th_29 = xa_r5a_lpf_apply(2, 20, True, __th_28)
    __th_30 = xa_r5a_lpf_apply(5, 20, None, __th_29)
    return cons([sym("lbl"), ldone], __th_30)

# Store 8 transposed V-chunk rows from v0..v7 into [x7 + r*x2]: kind 0=all-HEV (2B), 1=Inner (4B), 2=MB (6B).
# local
def xa_r5a_lpf_vst_loop(r, kind, acc):
    if (r >= 8):
        return acc
    else:
        a0 = cons(xa_r4a_r2(1309162496, 14, r), acc)
        return xa_r5a_lpf_vst_loop((r + 1), kind, ((lambda __th_1: xa_sba_s("ub 14 14 24 63;si 13 7 1;str-h 14 13 0;ar 7 7 2", __th_1))(a0) if al_num_eq(kind, 0) else ((lambda __th_1: xa_sba_s("ub 14 14 16 63;si 13 7 2;sw 14 13 0;ar 7 7 2", __th_1))(a0) if al_num_eq(kind, 1) else (
            lambda __th_1:
                xa_sba_s("ub 14 14 8 63;si 13 7 3;sw 14 13 0;ub 14 14 32 63;ai 13 7 1;str-h 14 13 0;ar 7 7 2", __th_1)
        )(a0))))

# Emit `rt_r5_vp8_lpf_hw(x0=mcm, x1=dp, x2=stride, x3=blh) -> x0=cnt` (VP8-only leaf: single-MB LPF + LPF-plane + P0!).
# local
def xa_r5a_vp8_lpf_ir(lbl):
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
                                                                                                                                                xa_sba_s("l .Lr5l_exit;sx 31 28 224;ret", __th_17)
                                                                                                                                        )(xa_r5a_vp8_lpf_plane_onto(__th_16))
                                                                                                                                )(xa_r5a_vp8_p0_row_onto(__th_15))
                                                                                                                        )(xa_r5a_vp8_res_onto(__th_14))
                                                                                                                )(xa_sba_s("l .Lqt;si 11 11 1;cz 11 .Lq6;ub 14 2 61 60;ar 1 1 14;b .Lq2D;l .Lq6;mr 0 4;sx 31 28 224;ret;l .Lq2u;ci 15 1;bc eq .Lr5a_vp8_res;ci 15 9;bc eq .Lr5a_vp8_p0;ci 15 11;bc eq .Lr5a_vp8_lpfp;mz 0 0 0;b .Lr5l_exit", __th_13))
                                                                                                        )(xa_r5a_lpf_vst_loop(0, 0, __th_12))
                                                                                                )(xa_sba_s("b .Lqt;l .Lq2E", __th_11))
                                                                                        )(xa_r5a_lpf_vst_loop(0, 1, __th_10))
                                                                                )(xa_sba_s("b .Lqt;l .Lq2F", __th_9))
                                                                        )(xa_r5a_lpf_vst_loop(0, 2, __th_8))
                                                                )(xa_sba_s("mr 7 1;cz 12 .Lq2E;cz 10 .Lq2F", __th_7))
                                                        )(xa_r5a_lpf_tr8x8(__th_6))
                                                )(xa_r5a_lpf_core(".Lq05", ".Lqt", True, __th_5))
                                        )(xa_r5a_lpf_tr8x8(__th_4))
                                )(xa_sba_s("sr 7 1 2;sr 7 7 2;sr 7 7 2;ci 4 16;bc ne .Lq2y;cz 12 .Lq2z;cz 10 .Lq2A;sq 1 7 0;l .Lq2A;ar 7 7 2;sq 2 7 0;ar 7 7 2;sq 3 7 0;ar 7 7 2;sq 4 7 0;ar 7 7 2;sq 5 7 0;cz 10 .Lq6;ar 7 7 2;sq 6 7 0;b .Lq6;l .Lq2z;ar 7 7 2;ar 7 7 2;sq 3 7 0;ar 7 7 2;sq 4 7 0;b .Lq6;l .Lq2y;cz 12 .Lq2B;cz 10 .Lq2C;qf 1 7;l .Lq2C;ar 7 7 2;qf 2 7;ar 7 7 2;qf 3 7;ar 7 7 2;qf 4 7;ar 7 7 2;qf 5 7;cz 10 .Lq6;ar 7 7 2;qf 6 7;b .Lq6;l .Lq2B;ar 7 7 2;ar 7 7 2;qf 3 7;ar 7 7 2;qf 4 7;b .Lq6;l .Lq05;ub 11 4 3 63;l .Lq2D;si 7 1 4;q4 0 7;ar 7 7 2;q4 1 7;ar 7 7 2;q4 2 7;ar 7 7 2;q4 3 7;ar 7 7 2;q4 4 7;ar 7 7 2;q4 5 7;ar 7 7 2;q4 6 7;ar 7 7 2;q4 7 7", __th_3))
                        )(xa_r5a_lpf_core(".Lq5O", ".Lq6", None, __th_2))
                )(xa_sba_s("ub 15 0 16 19;nz 15 .Lq2u;l .Lq5N;ub 4 0 4 11;ub 5 3 8 15;ub 6 3 16 23;ub 6 6 63 62;ai 6 6 1;ub 8 3 0 7;ub 0 0 0 3;mz 10 0 0;ci 0 2;bc hs .Lq2v;mz 10 1 0;l .Lq2v;ub 9 0 0 0;nz 9 .Lq05;sr 7 1 2;sr 7 7 2;sr 7 7 2;sr 7 7 2;ci 4 16;bc ne .Lq2w;lq 0 7 0;ar 7 7 2;lq 1 7 0;ar 7 7 2;lq 2 7 0;ar 7 7 2;lq 3 7 0;ar 7 7 2;lq 4 7 0;ar 7 7 2;lq 5 7 0;ar 7 7 2;lq 6 7 0;ar 7 7 2;lq 7 7 0;b .Lq2x;l .Lq2w;q4 0 7;ar 7 7 2;q4 1 7;ar 7 7 2;q4 2 7;ar 7 7 2;q4 3 7;ar 7 7 2;q4 4 7;ar 7 7 2;q4 5 7;ar 7 7 2;q4 6 7;ar 7 7 2;q4 7 7;l .Lq2x", __th_1))
        )([[sym("lbl"), lbl]])
    )

# Load access width in bytes for simple GPR loads usable as gap-1 `x16 -> x17` middle ops, or 0.
# local
def xa_be_a64_g1_load_sz(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("ldur-x")):
        return 8
    elif al_equal(__xar_case_k, sym("ldr-w")) or al_equal(__xar_case_k, sym("ldur-w")) or al_equal(__xar_case_k, sym("ldrsw-x")) or al_equal(__xar_case_k, sym("ldursw-x")):
        return 4
    elif al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("ldur-h")) or al_equal(__xar_case_k, sym("ldrsh-x")) or al_equal(__xar_case_k, sym("ldursh-x")):
        return 2
    elif al_equal(__xar_case_k, sym("ldr-b")) or al_equal(__xar_case_k, sym("ldur-b")) or al_equal(__xar_case_k, sym("ldrsb-x")) or al_equal(__xar_case_k, sym("ldursb-x")):
        return 1
    else:
        return 0

# True when `ins` is a safe middle op writing `x16` that can be retargeted to `x17` and hoisted across `(str/stur 16 B o0)`.
# local
def xa_be_a64_g1_x16_mid_ok_p(ins, b, o0):
    op = head(ins)
    if (not al_equal(nth(1, ins), 16)):
        return None
    else:
        ud = xa_be_a64_peep_live_ud(ins, 0, 0, None)
        use = (ud & 536870911)
        if (not al_num_eq((use & 131072), 0)):
            return None
        else:
            lsz = xa_be_a64_g1_load_sz(op)
            if (lsz > 0):
                lb = nth(2, ins)
                lo = nth(3, ins)
                return (
                    (al_bool(al_num_eq(lb, 29)) and al_bool(al_num_eq(b, 28))) or
                    (
                        (al_bool(al_num_eq(lb, 28)) and al_bool(al_num_eq(b, 29))) or
                        (
                            al_bool(al_num_eq(lb, b)) and
                            (al_bool((al_wrap((lo + lsz)) <= o0)) or al_bool((al_wrap((o0 + 8)) <= lo)))
                        )
                    )
                )
            elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("movz")) or al_equal(__xar_k, sym("movn")) or al_equal(__xar_k, sym("mov-rr")) or al_equal(__xar_k, sym("add-i")) or al_equal(__xar_k, sym("sub-i")) or al_equal(__xar_k, sym("add-i12")) or al_equal(__xar_k, sym("sub-i12")) or al_equal(__xar_k, sym("add-r")) or al_equal(__xar_k, sym("sub-r")) or al_equal(__xar_k, sym("and-r")) or al_equal(__xar_k, sym("bic-r")) or al_equal(__xar_k, sym("orr-r")) or al_equal(__xar_k, sym("eor-r")) or al_equal(__xar_k, sym("orn-r")) or al_equal(__xar_k, sym("and-bm")) or al_equal(__xar_k, sym("and-bm0")) or al_equal(__xar_k, sym("orr-bm")) or al_equal(__xar_k, sym("orr-bm0")) or al_equal(__xar_k, sym("eor-bm")) or al_equal(__xar_k, sym("eor-bm0")) or al_equal(__xar_k, sym("ubfm")) or al_equal(__xar_k, sym("sbfm")) or al_equal(__xar_k, sym("neg-r")) or al_equal(__xar_k, sym("mvn-r")) or al_equal(__xar_k, sym("mul")) or al_equal(__xar_k, sym("madd")) or al_equal(__xar_k, sym("msub")) or al_equal(__xar_k, sym("lslv")) or al_equal(__xar_k, sym("lsrv")) or al_equal(__xar_k, sym("asrv")) or al_equal(__xar_k, sym("ror-i32")) or al_equal(__xar_k, sym("ror-i64")) or al_equal(__xar_k, sym("adr-lbl")) or al_equal(__xar_k, sym("adr-lbl-add")) or al_equal(__xar_k, sym("adr-ldr-x")) else None))(op)):
                return True
            else:
                return None

# Pair `(str/stur r0 B o0); mid; (str/stur r2 B o2)` via either gap-1 `x16 -> x17` rename or pure-op hoist, or nil.
def xa_be_a64_pair_gap1_store(xs, x17_ok):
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
            (not al_truthy(nth(1, m0))) and
            (not al_truthy(nth(1, m2))) and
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
            ok_align = (al_bool(al_num_eq((lo & 7), 0)) if al_truthy((fwd if al_truthy(fwd) else rev)) else None)
            q = (al_div(lo, 8) if al_truthy(ok_align) else 999)
            ok_base = (
                (
                    al_bool((q >= -64)) and
                    (
                        al_bool((q <= 63)) and
                        (
                            al_bool((not al_num_eq(b, 16))) and
                            (
                                al_bool((not al_num_eq(b, 17))) and
                                (
                                    (al_bool((not al_num_eq(b, 28))) or al_bool((lo >= 232))) and
                                    al_bool((not (al_num_eq(b, 29) and (lo >= -16) and (lo <= 8))))
                                )
                            )
                        )
                    )
                )
                if al_truthy(ok_align)
                else None
            )
            if (not al_truthy(ok_base)):
                return None
            elif (al_num_eq(r0, 16) and
                al_num_eq(r2, 16) and
                al_truthy(xa_be_a64_g1_x16_mid_ok_p(i1, b, o0)) and
                ((al_truthy(x17_ok) and al_truthy(xa_be_a64_peep_gpr_dead_in_p(tail_2, 17, 24))) or
                    (pairp(tail_2) and al_truthy(xa_be_a64_peep_gpr_dead_in_p(tail_2, 17, 24)))) and
                al_truthy(xa_be_a64_peep_gpr_dead_in_p(tail_2, 16, 24))):
                i1n = cons(head(i1), cons(17, tail(tail(i1))))
                rlo = (16 if al_truthy(fwd) else 17)
                rhi = (17 if al_truthy(fwd) else 16)
                return cons(tail_2, [i1n, [sym("stp-off"), rlo, rhi, b, q]])
            elif ((not al_num_eq(r0, r2)) and
                (r2 < 29) and
                (not al_num_eq(r2, b)) and
                al_equal(nth(1, i1), r2) and
                (al_truthy(xa_be_a64_peep_pure_reg_mid_p(i1)) or
                    al_truthy((
                        lambda lsz:
                            (
                                (
                                    lambda lb, lo1:
                                        (
                                            (al_bool(al_num_eq(lb, 29)) and al_bool(al_num_eq(b, 28))) or
                                            (
                                                (al_bool(al_num_eq(lb, 28)) and al_bool(al_num_eq(b, 29))) or
                                                (
                                                    al_bool(al_num_eq(lb, b)) and
                                                    (al_bool((al_wrap((lo1 + lsz)) <= o0)) or al_bool((al_wrap((o0 + 8)) <= lo1)))
                                                )
                                            )
                                        )
                                )(nth(2, i1), nth(3, i1))
                                if (lsz > 0)
                                else None
                            )
                    )(xa_be_a64_g1_load_sz(head(i1)))))):
                rlo = (r0 if al_truthy(fwd) else r2)
                rhi = (r2 if al_truthy(fwd) else r0)
                return cons(tail_2, [i1, [sym("stp-off"), rlo, rhi, b, q]])
            elif (al_num_eq(b, 29) and
                al_eq(head(i1), sym("ldp-off")) and
                al_num_eq(nth(3, i1), 29) and
                al_truthy((
                    lambda ra, rb, lo1:
                        (
                            al_bool((not al_num_eq(ra, 29))) and
                            (
                                al_bool((not al_num_eq(rb, 29))) and
                                (
                                    al_bool((not al_num_eq(ra, r2))) and
                                    (
                                        al_bool((not al_num_eq(rb, r2))) and
                                        (al_bool((al_wrap((lo1 + 16)) <= lo)) or al_bool((al_wrap((lo + 16)) <= lo1)))
                                    )
                                )
                            )
                        )
                )(nth(1, i1), nth(2, i1), al_wrap((nth(4, i1) * 8))))):
                rlo = (r0 if al_truthy(fwd) else r2)
                rhi = (r2 if al_truthy(fwd) else r0)
                return cons(tail_2, [[sym("stp-off"), rlo, rhi, 29, q], i1])
            else:
                return None

# Adjacent + safe-slot gap-1 `ldp`/`stp` pairing pass run after `post-peep` to fuse newly exposed `xzr`, spill-reload, and CSE-cleared pairs.
# local
def xa_be_a64_pp_re_pair_loop(xs, fp_only, safe_min, acc):
    if (xs is None):
        return reverse(acc)
    elif (tail(xs) is None):
        return reverse(cons(head(xs), acc))
    else:
        i0 = head(xs)
        i1 = head(tail(xs))
        m0 = (xa_be_a64_peep_mem_info(i0) if al_truthy(fp_only) else None)
        p = (
            None
            if (al_truthy(fp_only) and ((m0 is None) or (not al_num_eq(nth(3, m0), 29))))
            else xa_be_a64_peep_try_pair_ldst(i0, i1)
        )
        if (not (p is None)):
            return xa_be_a64_pp_re_pair_loop(tail(tail(xs)), fp_only, safe_min, cons(p, acc))
        else:
            g1 = (
                None
                if (tail(tail(xs)) is None)
                else al_or(
                    (None if al_truthy(fp_only) else xa_be_a64_pp_gap1_safe(xs, safe_min)),
                    lambda: xa_be_a64_pp_gap1_load(xs, fp_only, safe_min)
                )
            )
            if (not (g1 is None)):
                return xa_be_a64_pp_re_pair_loop(head(g1), fp_only, safe_min, xa_rev_prepend(tail(g1), acc))
            else:
                return xa_be_a64_pp_re_pair_loop(tail(xs), fp_only, safe_min, cons(i0, acc))

# Safe gap-1 store pairing after `post-peep`: either middle op loads a private `[x29, safe-min..-16]` slot while
# storing to heap `b != 29`, OR stores target private `[x29, safe-min..-16]` slots while middle op loads heap `lb < 29`.
# local
def xa_be_a64_pp_gap1_safe(xs, safe_min):
    i0 = nth(0, xs)
    i1 = nth(1, xs)
    i2 = nth(2, xs)
    tail_2 = tail(tail(tail(xs)))
    m0 = xa_be_a64_peep_mem_info(i0)
    m2 = xa_be_a64_peep_mem_info(i2)
    lsz = xa_be_a64_g1_load_sz(head(i1))
    if (not ((not (m0 is None)) and
        (not (m2 is None)) and
        (lsz > 0) and
        al_eq(nth(0, m0), sym("x")) and
        al_eq(nth(0, m2), sym("x")) and
        (not al_truthy(nth(1, m0))) and
        (not al_truthy(nth(1, m2))) and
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
        ok_align = (al_bool(al_num_eq((lo & 7), 0)) if al_truthy((fwd if al_truthy(fwd) else rev)) else None)
        q = (al_div(lo, 8) if al_truthy(ok_align) else 999)
        lb = nth(2, i1)
        lo1 = nth(3, i1)
        disj_a = (
            al_bool((b < 29)) and
            (
                al_bool(al_num_eq(lb, 29)) and
                (
                    al_bool((lo1 >= safe_min)) and
                    (al_bool((lo1 < -8)) and (al_bool((not al_num_eq(b, 28))) or al_bool((lo >= 232))))
                )
            )
        )
        disj_b = (
            al_bool(al_num_eq(b, 29)) and
            (
                al_bool((lo >= safe_min)) and
                (
                    al_bool((lo < -16)) and
                    (al_bool((lb < 29)) and (al_bool((not al_num_eq(lb, 16))) and al_bool((not al_num_eq(lb, 17)))))
                )
            )
        )
        ok_base = (
            (
                (
                    (
                        ((disj_a if al_truthy(disj_a) else disj_b) if (not al_num_eq(b, 17)) else None)
                        if (not al_num_eq(b, 16))
                        else None
                    )
                    if (q <= 63)
                    else None
                )
                if (q >= -64)
                else None
            )
            if al_truthy(ok_align)
            else None
        )
        if (not al_truthy(ok_base)):
            return None
        elif (al_num_eq(r0, 16) and
            al_num_eq(r2, 16) and
            al_equal(nth(1, i1), 16) and
            (not al_num_eq(lb, 17)) and
            pairp(tail_2) and
            al_truthy(xa_be_a64_peep_gpr_dead_in_p(tail_2, 17, 24)) and
            al_truthy(xa_be_a64_peep_gpr_dead_in_p(tail_2, 16, 24))):
            i1n = cons(head(i1), cons(17, tail(tail(i1))))
            rlo = (16 if al_truthy(fwd) else 17)
            rhi = (17 if al_truthy(fwd) else 16)
            return cons(tail_2, [i1n, [sym("stp-off"), rlo, rhi, b, q]])
        elif ((not al_num_eq(r0, r2)) and (r2 < 29) and (not al_num_eq(r2, b)) and al_equal(nth(1, i1), r2)):
            rlo = (r0 if al_truthy(fwd) else r2)
            rhi = (r2 if al_truthy(fwd) else r0)
            return cons(tail_2, [i1, [sym("stp-off"), rlo, rhi, b, q]])
        else:
            return None

# Run lightweight adjacent + safe-slot gap-1 `ldp`/`stp` pairing after `post-peep` rules.
def xa_be_a64_pp_re_pair(xs, fp_only, safe_min):
    return xa_be_a64_pp_re_pair_loop(xs, fp_only, safe_min, None)

# True when opcode `op` is a pure single-GPR-def whose operand 1 can be retargeted to an immediately following `mov-rr`.
# local
def xa_be_a64_pp_retgt_ok_op_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movn")) or al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("add-i12")) or al_equal(__xar_case_k, sym("sub-i")) or al_equal(__xar_case_k, sym("sub-i12")) or al_equal(__xar_case_k, sym("add-r")) or al_equal(__xar_case_k, sym("sub-r")) or al_equal(__xar_case_k, sym("add-r-lsl")) or al_equal(__xar_case_k, sym("add-r-lsr")) or al_equal(__xar_case_k, sym("add-r-asr")) or al_equal(__xar_case_k, sym("sub-r-lsl")) or al_equal(__xar_case_k, sym("sub-r-lsr")) or al_equal(__xar_case_k, sym("sub-r-asr")) or al_equal(__xar_case_k, sym("and-r")) or al_equal(__xar_case_k, sym("bic-r")) or al_equal(__xar_case_k, sym("orr-r")) or al_equal(__xar_case_k, sym("eor-r")) or al_equal(__xar_case_k, sym("orn-r")) or al_equal(__xar_case_k, sym("and-r-lsl")) or al_equal(__xar_case_k, sym("and-r-lsr")) or al_equal(__xar_case_k, sym("and-r-asr")) or al_equal(__xar_case_k, sym("orr-r-lsl")) or al_equal(__xar_case_k, sym("orr-r-lsr")) or al_equal(__xar_case_k, sym("orr-r-asr")) or al_equal(__xar_case_k, sym("eor-r-lsl")) or al_equal(__xar_case_k, sym("eor-r-lsr")) or al_equal(__xar_case_k, sym("eor-r-asr")) or al_equal(__xar_case_k, sym("mul")) or al_equal(__xar_case_k, sym("smulh")) or al_equal(__xar_case_k, sym("umulh")) or al_equal(__xar_case_k, sym("sdiv")) or al_equal(__xar_case_k, sym("udiv")) or al_equal(__xar_case_k, sym("udiv32")) or al_equal(__xar_case_k, sym("madd")) or al_equal(__xar_case_k, sym("msub")) or al_equal(__xar_case_k, sym("and-bm")) or al_equal(__xar_case_k, sym("and-bm0")) or al_equal(__xar_case_k, sym("orr-bm")) or al_equal(__xar_case_k, sym("orr-bm0")) or al_equal(__xar_case_k, sym("eor-bm")) or al_equal(__xar_case_k, sym("eor-bm0")) or al_equal(__xar_case_k, sym("lslv")) or al_equal(__xar_case_k, sym("lsrv")) or al_equal(__xar_case_k, sym("asrv")) or al_equal(__xar_case_k, sym("rorv")) or al_equal(__xar_case_k, sym("rorv32")) or al_equal(__xar_case_k, sym("ror-i32")) or al_equal(__xar_case_k, sym("ror-i64")) or al_equal(__xar_case_k, sym("ubfm")) or al_equal(__xar_case_k, sym("sbfm")) or al_equal(__xar_case_k, sym("rbit")) or al_equal(__xar_case_k, sym("clz")) or al_equal(__xar_case_k, sym("rev")) or al_equal(__xar_case_k, sym("rev32")) or al_equal(__xar_case_k, sym("neg-r")) or al_equal(__xar_case_k, sym("mvn-r")) or al_equal(__xar_case_k, sym("cset")) or al_equal(__xar_case_k, sym("csel")) or al_equal(__xar_case_k, sym("csinc")) or al_equal(__xar_case_k, sym("csinv")) or al_equal(__xar_case_k, sym("csneg")) or al_equal(__xar_case_k, sym("adr-lbl")) or al_equal(__xar_case_k, sym("adr-lbl-add")) or al_equal(__xar_case_k, sym("fmov-xd")) or al_equal(__xar_case_k, sym("fmov-xs")) or al_equal(__xar_case_k, sym("fcvtzs-xd")) or al_equal(__xar_case_k, sym("v-umov-b")) or al_equal(__xar_case_k, sym("v-umov-h")) or al_equal(__xar_case_k, sym("v-umov-s")) or al_equal(__xar_case_k, sym("v-umov-d")) or al_equal(__xar_case_k, sym("v-smov-b")) or al_equal(__xar_case_k, sym("v-smov-h")) or al_equal(__xar_case_k, sym("v-smov-s")) or al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("ldur-x")) or al_equal(__xar_case_k, sym("ldr-w")) or al_equal(__xar_case_k, sym("ldur-w")) or al_equal(__xar_case_k, sym("ldrsw-x")) or al_equal(__xar_case_k, sym("ldursw-x")) or al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("ldur-h")) or al_equal(__xar_case_k, sym("ldrsh-x")) or al_equal(__xar_case_k, sym("ldursh-x")) or al_equal(__xar_case_k, sym("ldr-b")) or al_equal(__xar_case_k, sym("ldur-b")) or al_equal(__xar_case_k, sym("ldrsb-x")) or al_equal(__xar_case_k, sym("ldursb-x")) or al_equal(__xar_case_k, sym("ldr-rx")) or al_equal(__xar_case_k, sym("ldr-rw")) or al_equal(__xar_case_k, sym("ldrsw-rx")) or al_equal(__xar_case_k, sym("ldr-rh")) or al_equal(__xar_case_k, sym("ldrsh-rx")) or al_equal(__xar_case_k, sym("ldr-rb")) or al_equal(__xar_case_k, sym("ldrsb-rx")):
        return True
    else:
        return None

# Fold `(orr-bm/orr-bm0 r 31 immr imms)` + `(and-r/orr-r/eor-r/tst-r ...)` using `r` into 1-insn `*-bm`/`*-bm0`.
# local
def xa_be_a64_pp_fold_bm(ins, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p):
    op = head(ins)
    r = nth(1, ins)
    immr = nth(3, ins)
    imms = nth(4, ins)
    bm0 = al_eq(op, sym("orr-bm0"))
    op1 = head(i1)
    if ((al_eq(op1, sym("and-r")) or al_eq(op1, sym("orr-r")) or al_eq(op1, sym("eor-r"))) and
        (nth(1, i1) < 31) and
        (nth(2, i1) < 31) and
        (nth(3, i1) < 31)):
        d = nth(1, i1)
        a = nth(2, i1)
        b = nth(3, i1)
        other = (a if (al_num_eq(b, r) and (not al_num_eq(a, r))) else (b if (al_num_eq(a, r) and (not al_num_eq(b, r))) else -1))
        if ((other >= 0) and
            (al_num_eq(d, r) or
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
            nop = (lambda __xar_k: ((sym("and-bm0") if al_truthy(bm0) else sym("and-bm")) if al_equal(__xar_k, sym("and-r")) else ((sym("orr-bm0") if al_truthy(bm0) else sym("orr-bm")) if al_equal(__xar_k, sym("orr-r")) else (sym("eor-bm0") if al_truthy(bm0) else sym("eor-bm")))))(op1)
            return cons([nop, d, other, immr, imms], tail_2)
        else:
            return None
    elif (al_eq(op1, sym("tst-r")) and (nth(1, i1) < 31) and (nth(2, i1) < 31)):
        a = nth(1, i1)
        b = nth(2, i1)
        other = (a if (al_num_eq(b, r) and (not al_num_eq(a, r))) else (b if (al_num_eq(a, r) and (not al_num_eq(b, r))) else -1))
        if ((other >= 0) and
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
            return cons([(sym("tst-bm0") if al_truthy(bm0) else sym("tst-bm")), other, immr, imms], tail_2)
        else:
            return None
    else:
        return None

# Fold CFG-dead `ubfm`/`sbfm` shift + ALU/cmp/tst/`and-bm`/`sbfm` or 3-insn `lsr+lsl+orr` -> `ror-i64`.
# local
def xa_be_a64_pp_fold_shift(ins, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p):
    d = nth(1, ins)
    rn = nth(2, ins)
    op1 = head(i1)
    sk = xa_be_a64_peep_shift_kind(ins)
    if ((sk is None) or (not (rn < 31)) or (not (d < 31))):
        return None
    elif (al_eq(head(ins), sym("ubfm")) and
        al_eq(op1, sym("ubfm")) and
        pairp(tail_2) and
        al_eq(head(head(tail_2)), sym("orr-r")) and
        al_num_eq(nth(2, i1), rn) and
        (not al_num_eq(d, rn)) and
        (not al_num_eq(nth(1, i1), rn)) and
        (not al_num_eq(d, nth(1, i1)))):
        t2 = nth(1, i1)
        i2 = head(tail_2)
        tail2 = tail(tail_2)
        dst = nth(1, i2)
        a = nth(2, i2)
        b = nth(3, i2)
        s = (nth(3, ins) if (al_num_eq(nth(4, ins), 63) and
            (nth(3, ins) > 0) and
            al_num_eq(nth(3, i1), nth(3, ins)) and
            al_num_eq(nth(4, i1), al_wrap((nth(3, ins) - 1)))) else (nth(3, i1) if (al_num_eq(nth(4, i1), 63) and
            (nth(3, i1) > 0) and
            al_num_eq(nth(3, ins), nth(3, i1)) and
            al_num_eq(nth(4, ins), al_wrap((nth(3, i1) - 1)))) else 0))
        if ((s > 0) and
            (dst < 31) and
            ((al_num_eq(a, d) and al_num_eq(b, t2)) or (al_num_eq(a, t2) and al_num_eq(b, d))) and
            (al_num_eq(dst, d) or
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
                ))) and
            (al_num_eq(dst, t2) or
                al_truthy(xa_be_a64_pp_dead_after_p(
                    t2,
                    tail2,
                    lbl_m,
                    lin_m,
                    call_use_m,
                    single_ret_p,
                    single_ret_p,
                    raw_mv_p,
                    32
                )))):
            return cons([sym("ror-i64"), dst, rn, s], tail2)
        else:
            return None
    elif ((al_eq(head(sk), sym("lsr")) or al_eq(head(sk), sym("asr"))) and
        al_eq(op1, sym("and-bm")) and
        al_equal(nth(2, i1), d) and
        al_equal(nth(3, i1), 0) and
        (al_wrap((tail(sk) + nth(4, i1))) <= 63) and
        (nth(1, i1) < 31) and
        (al_equal(nth(1, i1), d) or
            al_truthy(xa_be_a64_pp_dead_after_p(
                d,
                tail_2,
                lbl_m,
                lin_m,
                call_use_m,
                single_ret_p,
                single_ret_p,
                raw_mv_p,
                32
            )))):
        return cons([sym("ubfm"), nth(1, i1), rn, tail(sk), al_wrap((tail(sk) + nth(4, i1)))], tail_2)
    elif (al_eq(head(sk), sym("asr")) and
        al_eq(op1, sym("sbfm")) and
        al_equal(nth(2, i1), d) and
        al_equal(nth(3, i1), 0) and
        (al_wrap((tail(sk) + nth(4, i1))) <= 63) and
        (nth(1, i1) < 31) and
        (al_equal(nth(1, i1), d) or
            al_truthy(xa_be_a64_pp_dead_after_p(
                d,
                tail_2,
                lbl_m,
                lin_m,
                call_use_m,
                single_ret_p,
                single_ret_p,
                raw_mv_p,
                32
            )))):
        return cons([sym("sbfm"), nth(1, i1), rn, tail(sk), al_wrap((tail(sk) + nth(4, i1)))], tail_2)
    elif (al_eq(op1, sym("cmp-r")) and
        al_equal(nth(2, i1), d) and
        (not al_equal(nth(1, i1), d)) and
        (nth(1, i1) < 31) and
        al_truthy(xa_be_a64_pp_dead_after_p(
            d,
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
                (lambda __xar_k: (sym("cmp-r-lsl") if al_equal(__xar_k, sym("lsl")) else (sym("cmp-r-lsr") if al_equal(__xar_k, sym("lsr")) else sym("cmp-r-asr"))))(head(sk)),
                nth(1, i1),
                rn,
                tail(sk)
            ],
            tail_2
        )
    elif (al_eq(op1, sym("tst-r")) and
        al_truthy(xa_be_a64_pp_dead_after_p(
            d,
            tail_2,
            lbl_m,
            lin_m,
            call_use_m,
            single_ret_p,
            single_ret_p,
            raw_mv_p,
            32
        ))):
        a = nth(1, i1)
        b = nth(2, i1)
        top = (lambda __xar_k: (sym("tst-r-lsl") if al_equal(__xar_k, sym("lsl")) else (sym("tst-r-lsr") if al_equal(__xar_k, sym("lsr")) else sym("tst-r-asr"))))(head(sk))
        if (al_equal(b, d) and (not al_equal(a, d)) and (a < 31)):
            return cons([top, a, rn, tail(sk)], tail_2)
        elif (al_equal(a, d) and (not al_equal(b, d)) and (b < 31)):
            return cons([top, b, rn, tail(sk)], tail_2)
        else:
            return None
    else:
        mop = xa_be_a64_peep_sh_op(op1, head(sk))
        if ((mop is None) or
            (not (nth(1, i1) < 31)) or
            (not (al_equal(nth(1, i1), d) or
                al_truthy(xa_be_a64_pp_dead_after_p(
                    d,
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
            dst = nth(1, i1)
            a = nth(2, i1)
            b = nth(3, i1)
            if (al_equal(b, d) and (not al_equal(a, d)) and (a < 31)):
                return cons([mop, dst, a, rn, tail(sk)], tail_2)
            elif ((not al_eq(op1, sym("sub-r"))) and al_equal(a, d) and (not al_equal(b, d)) and (b < 31)):
                return cons([mop, dst, b, rn, tail(sk)], tail_2)
            else:
                return None

# True when `ins` is a pure non-flag-touching op safe to cross for `cset r cc; <1..3 ops>; cmp-i r 0; csel`.
# local
def xa_be_a64_pp_noflag_mid_p(ins, r):
    op = head(ins)
    return (
        (
            lambda ud:
                (
                    lambda rb:
                        (
                            al_bool(al_num_eq((ud & rb), 0)) and
                            (
                                al_bool(al_num_eq(((ud >> 29) & rb), 0)) and
                                al_bool((not (al_eq(op, sym("movk")) and al_equal(nth(1, ins), r))))
                            )
                        )
                )(al_wrap((1 << (r & 63))))
        )(xa_be_a64_peep_live_ud(ins, 0, 0, None))
        if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("ldr-x")) or al_equal(__xar_k, sym("ldur-x")) or al_equal(__xar_k, sym("ldr-w")) or al_equal(__xar_k, sym("ldur-w")) or al_equal(__xar_k, sym("ldrsw-x")) or al_equal(__xar_k, sym("ldursw-x")) or al_equal(__xar_k, sym("ldr-h")) or al_equal(__xar_k, sym("ldur-h")) or al_equal(__xar_k, sym("ldrsh-x")) or al_equal(__xar_k, sym("ldursh-x")) or al_equal(__xar_k, sym("ldr-b")) or al_equal(__xar_k, sym("ldur-b")) or al_equal(__xar_k, sym("ldrsb-x")) or al_equal(__xar_k, sym("ldursb-x")) or al_equal(__xar_k, sym("ldr-d")) or al_equal(__xar_k, sym("ldur-d")) or al_equal(__xar_k, sym("ldr-s")) or al_equal(__xar_k, sym("ldur-s")) or al_equal(__xar_k, sym("ldr-q")) or al_equal(__xar_k, sym("ldur-q")) or al_equal(__xar_k, sym("movz")) or al_equal(__xar_k, sym("movn")) or al_equal(__xar_k, sym("movk")) or al_equal(__xar_k, sym("mov-rr")) or al_equal(__xar_k, sym("orr-bm")) or al_equal(__xar_k, sym("orr-bm0")) or al_equal(__xar_k, sym("and-bm")) or al_equal(__xar_k, sym("and-bm0")) or al_equal(__xar_k, sym("eor-bm")) or al_equal(__xar_k, sym("eor-bm0")) or al_equal(__xar_k, sym("add-i")) or al_equal(__xar_k, sym("sub-i")) or al_equal(__xar_k, sym("add-i12")) or al_equal(__xar_k, sym("sub-i12")) or al_equal(__xar_k, sym("add-r")) or al_equal(__xar_k, sym("sub-r")) or al_equal(__xar_k, sym("ubfm")) or al_equal(__xar_k, sym("sbfm")) or al_equal(__xar_k, sym("neg-r")) or al_equal(__xar_k, sym("mvn-r")) else None))(op))
        else None
    )

# Scan across 1..3 flag-preserving ops after `(cset r cc)` for `(cmp-i r 0); (csel dst a b ne/eq)`, returning `(out-xs . tail)` or nil.
# local
def xa_be_a64_pp_fold_cset_gap(r, cc, xs, mids, rem: int, lbl_m, lin_m, flag_m, call_use_m, single_ret_p, raw_mv_p):
    if ((xs is None) or (tail(xs) is None)):
        return None
    else:
        i0 = head(xs)
        i1 = head(tail(xs))
        tail_2 = tail(tail(xs))
        if (pairp(mids) and
            al_eq(head(i0), sym("cmp-i")) and
            al_equal(nth(1, i0), r) and
            al_equal(nth(2, i0), 0) and
            al_eq(head(i1), sym("csel")) and
            (not al_equal(nth(2, i1), r)) and
            (not al_equal(nth(3, i1), r)) and
            (al_equal(nth(4, i1), "ne") or al_equal(nth(4, i1), "eq") or al_equal(nth(4, i1), "e")) and
            (al_equal(nth(1, i1), r) or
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
                ))) and
            (not (flag_m is None)) and
            al_truthy(xa_be_a64_peep_flags_dead_next_p(tail_2, flag_m, 16))):
            eff = (cc if al_equal(nth(4, i1), "ne") else xa_be_a64_invert_cc(cc))
            return cons(
                xa_append_fast(reverse(mids), [[sym("csel"), nth(1, i1), nth(2, i1), nth(3, i1), eff]]),
                tail_2
            )
        elif ((rem > 0) and al_truthy(xa_be_a64_pp_noflag_mid_p(i0, r))):
            return xa_be_a64_pp_fold_cset_gap(r, cc, tail(xs), cons(i0, mids), al_wrap((rem - 1)), lbl_m, lin_m, flag_m, call_use_m, single_ret_p, raw_mv_p)
        else:
            return None

# Public entry to `xa-be-a64-pp-fold-shift` for gap-1 shift fusion in `xa_be_a64_media_leaf.aln`.
def xa_be_a64_pp_fold_shift_pub(ins, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p):
    return xa_be_a64_pp_fold_shift(ins, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)

# Fold `(mov-rr r s)` into immediately following register-offset load/store `(ldr/str-r* rt rn rm sbit)`.
# local
def xa_be_a64_pp_fold_mov_ldrx(r, s, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p):
    return xa_be_a64_pp_fold_mov_memrx(r, s, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)

# CFG-liveness post-peephole extension: bitmask fold, shift-ALU/ubfx/sbfx/ror, mul->madd/msub, tst->tbz/tbnz, mov retarget/ldrx.
def xa_be_a64_pp_ext_rule(ins, r1, lbl_m, lin_m, flag_m, call_use_m, single_ret_p, raw_mv_p):
    if (r1 is None):
        return None
    else:
        op = head(ins)
        i1 = head(r1)
        tail_2 = tail(r1)
        if ((al_eq(op, sym("orr-bm")) or al_eq(op, sym("orr-bm0"))) and
            al_equal(nth(2, ins), 31) and
            (nth(1, ins) < 31) and
            (not (xa_be_a64_pp_fold_bm(ins, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p) is None))):
            return xa_be_a64_pp_fold_bm(ins, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)
        elif ((al_eq(op, sym("ubfm")) or al_eq(op, sym("sbfm"))) and
            (not (xa_be_a64_pp_fold_shift(ins, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p) is None))):
            return xa_be_a64_pp_fold_shift(ins, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)
        elif (al_eq(op, sym("mul")) and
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
                )))):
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
        elif (al_eq(op, sym("tst-bm")) and
            al_equal(nth(3, ins), 0) and
            (nth(1, ins) < 31) and
            al_eq(head(i1), sym("bcond")) and
            (al_equal(nth(1, i1), "eq") or al_equal(nth(1, i1), "e") or al_equal(nth(1, i1), "ne")) and
            (not (flag_m is None)) and
            al_truthy(xa_be_a64_peep_flags_dead_both_p(tail_2, nth(2, i1), flag_m))):
            bit = (al_wrap((64 - nth(2, ins))) & 63)
            return cons(
                [(sym("tbnz") if al_equal(nth(1, i1), "ne") else sym("tbz")), nth(1, ins), bit, nth(2, i1)],
                tail_2
            )
        elif (al_eq(head(i1), sym("mov-rr")) and
            al_truthy(xa_be_a64_pp_retgt_ok_op_p(op)) and
            (nth(1, ins) < 29) and
            (nth(1, i1) < 29) and
            al_num_eq(nth(2, i1), nth(1, ins)) and
            (not al_num_eq(nth(1, i1), nth(1, ins))) and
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
            return cons(cons(op, cons(nth(1, i1), tail(tail(ins)))), tail_2)
        elif (al_eq(op, sym("mov-rr")) and
            (nth(1, ins) < 29) and
            (nth(2, ins) < 29) and
            (not al_num_eq(nth(1, ins), nth(2, ins))) and
            (not (xa_be_a64_pp_fold_mov_ldrx(nth(1, ins), nth(2, ins), i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p) is None))):
            return xa_be_a64_pp_fold_mov_ldrx(nth(1, ins), nth(2, ins), i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)
        else:
            return xa_be_a64_pp_ext_rule_w2(ins, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)

# Try non-adjacent `cset r cc; <1..3 non-flag ops>; cmp-i r 0; csel` fold, returning `(out-xs . tail)` or nil.
def xa_be_a64_pp_try_cset_gap(ins, r1, lbl_m, lin_m, flag_m, call_use_m, single_ret_p, raw_mv_p):
    if (al_eq(head(ins), sym("cset")) and (nth(1, ins) < 29) and (xa_be_a64_cc_code(nth(2, ins)) < 14)):
        return xa_be_a64_pp_fold_cset_gap(nth(1, ins), nth(2, ins), r1, None, 3, lbl_m, lin_m, flag_m, call_use_m, single_ret_p, raw_mv_p)
    else:
        return None

# Remove every entry `(k -> expr)` in `vm` where `k` or `expr`'s source reg is overwritten by bitmask `dm`.
# local
def xa_be_a64_vcse_kill(ks, dm, vm):
    if (ks is None):
        return vm
    else:
        k = head(ks)
        e = vm.get(k)
        hit = (
            True
            if (not al_num_eq((dm & al_wrap((1 << (k & 63)))), 0))
            else (
                (
                    lambda t0:
                        (
                            (
                                al_eq(t0, sym("add-i")) or
                                (al_eq(t0, sym("sub-i")) or (al_eq(t0, sym("sbfm")) or al_eq(t0, sym("ubfm"))))
                            ) and
                            al_bool((not al_num_eq((dm & al_wrap((1 << (nth(1, e) & 63)))), 0)))
                        )
                )(head(e))
                if pairp(e)
                else None
            )
        )
        return xa_be_a64_vcse_kill(tail(ks), dm, (map_del(vm, k) if al_truthy(hit) else vm))

# Extract trackable pure value-number expression `(tag ...)` for GPR def `ins`, or nil.
# local
def xa_be_a64_vcse_expr(ins):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("sub-i")):
        if ((nth(1, ins) < 29) and (nth(2, ins) < 29) and (not al_num_eq(nth(1, ins), nth(2, ins)))):
            return [op, nth(2, ins), nth(3, ins)]
        else:
            return None
    elif al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movn")):
        if (nth(1, ins) < 29):
            return [op, nth(2, ins), nth(3, ins)]
        else:
            return None
    elif al_equal(__xar_case_k, sym("orr-bm")) or al_equal(__xar_case_k, sym("orr-bm0")):
        if ((nth(1, ins) < 29) and al_equal(nth(2, ins), 31)):
            return [op, nth(3, ins), nth(4, ins)]
        else:
            return None
    elif al_equal(__xar_case_k, sym("sbfm")) or al_equal(__xar_case_k, sym("ubfm")):
        if ((nth(1, ins) < 29) and (nth(2, ins) < 29) and (not al_num_eq(nth(1, ins), nth(2, ins)))):
            return [op, nth(2, ins), nth(3, ins), nth(4, ins)]
        else:
            return None
    else:
        return None

# Fold `and-r`/`orr-r`/`eor-r`/`tst-r` when one operand is tracked in `vm` as an `orr-bm`/`orr-bm0` bitmask constant.
# local
def xa_be_a64_vcse_bm_fold(ins, vm):
    op = head(ins)
    if ((al_eq(op, sym("and-r")) or al_eq(op, sym("orr-r")) or al_eq(op, sym("eor-r"))) and
        (nth(1, ins) < 31) and
        (nth(2, ins) < 31) and
        (nth(3, ins) < 31)):
        d = nth(1, ins)
        a = nth(2, ins)
        b = nth(3, ins)
        eb = (vm.get(b) if (b in vm) else None)
        ea = (
            vm.get(a)
            if (((eb is None) or (not (al_eq(head(eb), sym("orr-bm")) or al_eq(head(eb), sym("orr-bm0"))))) and
                (a in vm))
            else None
        )
        use_b = (
            pairp(eb) and
            (
                (al_eq(head(eb), sym("orr-bm")) or al_eq(head(eb), sym("orr-bm0"))) and
                al_bool((not al_num_eq(a, b)))
            )
        )
        use_a = (
            al_bool((not al_truthy(use_b))) and
            (
                pairp(ea) and
                (
                    (al_eq(head(ea), sym("orr-bm")) or al_eq(head(ea), sym("orr-bm0"))) and
                    al_bool((not al_num_eq(a, b)))
                )
            )
        )
        if al_truthy(use_b):
            bm0 = al_eq(head(eb), sym("orr-bm0"))
            return [
                (lambda __xar_k: ((sym("and-bm0") if al_truthy(bm0) else sym("and-bm")) if al_equal(__xar_k, sym("and-r")) else ((sym("orr-bm0") if al_truthy(bm0) else sym("orr-bm")) if al_equal(__xar_k, sym("orr-r")) else (sym("eor-bm0") if al_truthy(bm0) else sym("eor-bm")))))(op),
                d,
                a,
                nth(1, eb),
                nth(2, eb)
            ]
        elif al_truthy(use_a):
            bm0 = al_eq(head(ea), sym("orr-bm0"))
            return [
                (lambda __xar_k: ((sym("and-bm0") if al_truthy(bm0) else sym("and-bm")) if al_equal(__xar_k, sym("and-r")) else ((sym("orr-bm0") if al_truthy(bm0) else sym("orr-bm")) if al_equal(__xar_k, sym("orr-r")) else (sym("eor-bm0") if al_truthy(bm0) else sym("eor-bm")))))(op),
                d,
                b,
                nth(1, ea),
                nth(2, ea)
            ]
        else:
            return None
    elif (al_eq(op, sym("tst-r")) and (nth(1, ins) < 31) and (nth(2, ins) < 31)):
        a = nth(1, ins)
        b = nth(2, ins)
        eb = (vm.get(b) if (b in vm) else None)
        ea = (
            vm.get(a)
            if (((eb is None) or (not (al_eq(head(eb), sym("orr-bm")) or al_eq(head(eb), sym("orr-bm0"))))) and
                (a in vm))
            else None
        )
        if (pairp(eb) and
            (al_eq(head(eb), sym("orr-bm")) or al_eq(head(eb), sym("orr-bm0"))) and
            (not al_num_eq(a, b))):
            return [(sym("tst-bm0") if al_eq(head(eb), sym("orr-bm0")) else sym("tst-bm")), a, nth(1, eb), nth(2, eb)]
        elif (pairp(ea) and
            (al_eq(head(ea), sym("orr-bm")) or al_eq(head(ea), sym("orr-bm0"))) and
            (not al_num_eq(a, b))):
            return [(sym("tst-bm0") if al_eq(head(ea), sym("orr-bm0")) else sym("tst-bm")), b, nth(1, ea), nth(2, ea)]
        else:
            return None
    else:
        return None

# Intersect two available-expression maps (`'top` is the lattice identity element).
# local
def xa_be_a64_acse_meet_keys(ks, m1, m2, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        v = m1.get(k)
        return xa_be_a64_acse_meet_keys(tail(ks), m1, m2, (map_put(acc, k, v) if ((k in m2) and al_equal(m2.get(k), v)) else acc))

# Lattice meet `m1 ^ m2` for forward available-expression dataflow.
# local
def xa_be_a64_acse_meet(m1, m2):
    if al_eq(m1, sym("top")):
        return m2
    elif al_eq(m2, sym("top")):
        return m1
    elif (al_num_eq(al_len(m1), 0) or al_num_eq(al_len(m2), 0)):
        return {}
    else:
        return xa_be_a64_acse_meet_keys(map_keys(m1), m1, m2, {})

# True when two available-expression maps have identical key/value bindings.
# local
def xa_be_a64_acse_eq_keys(ks, m1, m2):
    if (ks is None):
        return True
    elif ((head(ks) in m2) and al_equal(m1.get(head(ks)), m2.get(head(ks)))):
        return xa_be_a64_acse_eq_keys(tail(ks), m1, m2)
    else:
        return None

# Compare two available-expression states (`'top` or map) for fixpoint convergence.
# local
def xa_be_a64_acse_state_eq_p(a, b):
    if al_eq(a, b):
        return True
    elif (al_eq(a, sym("top")) or al_eq(b, sym("top"))):
        return None
    elif (not al_num_eq(al_len(a), al_len(b))):
        return None
    else:
        return xa_be_a64_acse_eq_keys(map_keys(a), a, b)

# Split AArch64 IR list `xs` into basic blocks `(vec-of (list insns-list succ-lbls ft-p))` + `lbl -> bid` map, or nil if `br`.
# local
def xa_be_a64_acse_split(xs, bid: int, cur_rev, lbl_m, blks_rev):
    if (xs is None):
        all = (cons([reverse(cur_rev), None, None], blks_rev) if pairp(cur_rev) else blks_rev)
        return cons(xa_air_list_to_vec(reverse(all)), lbl_m)
    else:
        ins = head(xs)
        op = head(ins)
        r1 = tail(xs)
        if al_eq(op, sym("br")):
            return None
        elif al_eq(op, sym("lbl")):
            if (cur_rev is None):
                return xa_be_a64_acse_split(r1, bid, [ins], map_put(lbl_m, head(tail(ins)), bid), blks_rev)
            else:
                nb = al_wrap((bid + 1))
                return xa_be_a64_acse_split(r1, nb, [ins], map_put(lbl_m, head(tail(ins)), nb), cons([reverse(cur_rev), None, True], blks_rev))
        elif (al_eq(op, sym("b")) or al_eq(op, sym("b-far"))):
            return xa_be_a64_acse_split(r1, al_wrap((bid + 1)), None, lbl_m, cons([reverse(cons(ins, cur_rev)), [head(tail(ins))], None], blks_rev))
        elif (al_eq(op, sym("ret")) or al_eq(op, sym("brk"))):
            return xa_be_a64_acse_split(r1, al_wrap((bid + 1)), None, lbl_m, cons([reverse(cons(ins, cur_rev)), None, None], blks_rev))
        elif al_truthy((lambda tgt: al_bool((not (tgt is None))))(xa_be_a64_lh_jmp_tgt(ins))):
            return xa_be_a64_acse_split(r1, al_wrap((bid + 1)), None, lbl_m, cons([reverse(cons(ins, cur_rev)), [xa_be_a64_lh_jmp_tgt(ins)], True], blks_rev))
        else:
            return xa_be_a64_acse_split(r1, bid, cons(ins, cur_rev), lbl_m, blks_rev)

# Transfer one basic block's instruction list `insns` through available-expression map `vm`, returning `out-vm`.
# local
def xa_be_a64_acse_xfer(insns, vm):
    if (insns is None):
        return vm
    else:
        ins = head(insns)
        op = head(ins)
        r1 = tail(insns)
        if (al_eq(op, sym("bl")) or al_eq(op, sym("blr")) or al_eq(op, sym("svc"))):
            return xa_be_a64_acse_xfer(r1, {})
        elif al_truthy((lambda e: al_bool((not (e is None))))(xa_be_a64_vcse_expr(ins))):
            e = xa_be_a64_vcse_expr(ins)
            d = nth(1, ins)
            if ((d in vm) and al_equal(vm.get(d), e)):
                return xa_be_a64_acse_xfer(r1, vm)
            else:
                return xa_be_a64_acse_xfer(r1, map_put(xa_be_a64_vcse_kill(map_keys(vm), al_wrap((1 << (d & 63))), vm), d, e))
        else:
            ud = xa_be_a64_peep_live_ud(ins, 0, 0, None)
            dm0 = (ud >> 29)
            dm = (
                (dm0 | al_wrap((1 << (nth(1, ins) & 63))))
                if (al_eq(op, sym("movk")) and (nth(1, ins) < 29))
                else dm0
            )
            vm1 = ({} if al_num_eq(ud, 536870911) else (vm if al_num_eq(dm, 0) else xa_be_a64_vcse_kill(map_keys(vm), dm, vm)))
            return xa_be_a64_acse_xfer(r1, vm1)

# Propagate `out-vm` across a basic-block boundary into `tbid`, stripping `x16`/`x17` (AArch64 veneer/A-CSP discipline).
# local
def xa_be_a64_acse_prop_edge(tbid: int, nb: int, out_vm, in_m, chg):
    if ((tbid < 0) or (tbid >= nb)):
        return cons(chg, in_m)
    else:
        safe_vm = (
            out_vm
            if al_num_eq(al_len(out_vm), 0)
            else xa_be_a64_vcse_kill(map_keys(out_vm), 196608, out_vm)
        )
        old = (in_m.get(tbid) if (tbid in in_m) else sym("top"))
        nw = xa_be_a64_acse_meet(old, safe_vm)
        if al_truthy(xa_be_a64_acse_state_eq_p(old, nw)):
            return cons(chg, in_m)
        else:
            return cons(True, map_put(in_m, tbid, nw))

# One forward sweep of Kildall available-expression dataflow over `bvec[0..nb)`.
# local
def xa_be_a64_acse_sweep(bvec, i: int, nb: int, lbl_m, in_m, chg):
    if (i >= nb):
        return cons(chg, in_m)
    else:
        st = (in_m.get(i) if (i in in_m) else sym("top"))
        if al_eq(st, sym("top")):
            return xa_be_a64_acse_sweep(bvec, al_wrap((i + 1)), nb, lbl_m, in_m, chg)
        else:
            blk = al_vec_ref(bvec, i)
            out_vm = xa_be_a64_acse_xfer(nth(0, blk), st)
            succs = nth(1, blk)
            ft_p = nth(2, blk)
            r1 = (
                xa_be_a64_acse_prop_edge(lbl_m.get(head(succs)), nb, out_vm, in_m, chg)
                if (pairp(succs) and (head(succs) in lbl_m))
                else cons(chg, in_m)
            )
            r2 = (
                xa_be_a64_acse_prop_edge(al_wrap((i + 1)), nb, out_vm, tail(r1), head(r1))
                if al_truthy(ft_p)
                else r1
            )
            return xa_be_a64_acse_sweep(bvec, al_wrap((i + 1)), nb, lbl_m, tail(r2), head(r2))

# Iterate available-expression dataflow to exact fixpoint (`<= rem` sweeps), returning `in-m` or nil if unconverged.
# local
def xa_be_a64_acse_solve(bvec, nb: int, lbl_m, in_m, rem: int):
    if (rem <= 0):
        return None
    else:
        r = xa_be_a64_acse_sweep(bvec, 0, nb, lbl_m, in_m, None)
        if (not al_truthy(head(r))):
            return tail(r)
        else:
            return xa_be_a64_acse_solve(bvec, nb, lbl_m, tail(r), al_wrap((rem - 1)))

# Rewrite one basic block using converged entry available-expression map `vm`, appending reversed output onto `acc`.
# local
def xa_be_a64_acse_rw_blk(insns, vm, acc):
    if (insns is None):
        return acc
    else:
        ins = head(insns)
        op = head(ins)
        r1 = tail(insns)
        if (al_eq(op, sym("bl")) or al_eq(op, sym("blr")) or al_eq(op, sym("svc"))):
            return xa_be_a64_acse_rw_blk(r1, {}, cons(ins, acc))
        elif al_truthy((lambda e: al_bool((not (e is None))))(xa_be_a64_vcse_expr(ins))):
            e = xa_be_a64_vcse_expr(ins)
            d = nth(1, ins)
            if ((d in vm) and al_equal(vm.get(d), e)):
                return xa_be_a64_acse_rw_blk(r1, vm, acc)
            else:
                return xa_be_a64_acse_rw_blk(r1, map_put(xa_be_a64_vcse_kill(map_keys(vm), al_wrap((1 << (d & 63))), vm), d, e), cons(ins, acc))
        elif al_truthy((lambda bf: al_bool((not (bf is None))))(xa_be_a64_vcse_bm_fold(ins, vm))):
            bf = xa_be_a64_vcse_bm_fold(ins, vm)
            dm = (xa_be_a64_peep_live_ud(bf, 0, 0, None) >> 29)
            vm1 = (vm if al_num_eq(dm, 0) else xa_be_a64_vcse_kill(map_keys(vm), dm, vm))
            return xa_be_a64_acse_rw_blk(r1, vm1, cons(bf, acc))
        else:
            ud = xa_be_a64_peep_live_ud(ins, 0, 0, None)
            dm0 = (ud >> 29)
            dm = (
                (dm0 | al_wrap((1 << (nth(1, ins) & 63))))
                if (al_eq(op, sym("movk")) and (nth(1, ins) < 29))
                else dm0
            )
            vm1 = ({} if al_num_eq(ud, 536870911) else (vm if al_num_eq(dm, 0) else xa_be_a64_vcse_kill(map_keys(vm), dm, vm)))
            return xa_be_a64_acse_rw_blk(r1, vm1, cons(ins, acc))

# Emit rewritten IR across all blocks `bvec[0..nb)` using converged `in-m`.
# local
def xa_be_a64_acse_rw_all(bvec, i: int, nb: int, in_m, acc):
    if (i >= nb):
        return reverse(acc)
    else:
        blk = al_vec_ref(bvec, i)
        st = (in_m.get(i) if (i in in_m) else sym("top"))
        vm = ({} if al_eq(st, sym("top")) else st)
        return xa_be_a64_acse_rw_all(bvec, al_wrap((i + 1)), nb, in_m, xa_be_a64_acse_rw_blk(nth(0, blk), vm, acc))

# Seed `in-m` with empty `(map)` for every local label whose address is taken via `adr-lbl`/`adr-lbl-add` (e.g. catch handlers).
# local
def xa_be_a64_acse_seed_adr(xs, lbl_m, in_m):
    if (xs is None):
        return in_m
    else:
        ins = head(xs)
        op = head(ins)
        in1 = (
            map_put(in_m, lbl_m.get(nth(2, ins)), {})
            if ((al_eq(op, sym("adr-lbl")) or al_eq(op, sym("adr-lbl-add"))) and (nth(2, ins) in lbl_m))
            else in_m
        )
        return xa_be_a64_acse_seed_adr(tail(xs), lbl_m, in1)

# CFG-wide Kildall available-expression CSE (`add-i`/`sub-i`/`movz`/`orr-bm`/`sbfm`/`ubfm`) + bitmask immediate folding.
# Eliminates redundant `add x16, base, #disp` across negative-index cold diamonds and loops, failing closed if unconverged.
def xa_be_a64_pp_val_cse(xs):
    sp = xa_be_a64_acse_split(xs, 0, None, {}, None)
    if (sp is None):
        return xs
    else:
        bvec = head(sp)
        lbl_m = tail(sp)
        nb = al_len(bvec)
        if (al_num_eq(nb, 0) or (nb > 800)):
            return xs
        else:
            in0 = xa_be_a64_acse_seed_adr(xs, lbl_m, map_put({}, 0, {}))
            in_m = xa_be_a64_acse_solve(bvec, nb, lbl_m, in0, 8)
            if (in_m is None):
                return xs
            else:
                return xa_be_a64_acse_rw_all(bvec, 0, nb, in_m, None)

# Collect referenced branch/address-target labels into a map, or return `nil` if indirect `br` exists.
# local
def xa_be_a64_pp_ref_lbls(xs, m):
    if (xs is None):
        return m
    else:
        ins = head(xs)
        op = head(ins)
        if al_eq(op, sym("br")):
            return None
        else:
            tgt = (lambda __xar_k: (head(tail(ins)) if al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) else (nth(2, ins) if al_equal(__xar_k, sym("adr-lbl")) or al_equal(__xar_k, sym("adr-lbl-add")) or al_equal(__xar_k, sym("adr-ldr-x")) else (nth(3, ins) if al_equal(__xar_k, sym("adr-str-x")) else xa_be_a64_lh_jmp_tgt(ins)))))(op)
            return xa_be_a64_pp_ref_lbls(tail(xs), (m if (tgt is None) else map_put(m, tgt, True)))

# Delete every `[x29, off]` entry in `fm` whose current mapped register equals `r`.
# local
def xa_be_a64_fp_kill_offs(offs, r: int, fm):
    if (offs is None):
        return fm
    else:
        o = head(offs)
        cur = fm.get(o)
        return xa_be_a64_fp_kill_offs(tail(offs), r, (map_del(fm, o) if (numberp(cur) and al_num_eq(cur, r)) else fm))

# Remove all `[x29, off] -> r` entries from state `st` (`st[0..28]` reverse lists, `st[29]` forward map) in O(k).
# local
# !unique: st: !vec, -> !vec
def xa_be_a64_fp_kill_reg(r: int, st: list[Any]) -> list[Any]:
    offs = al_vec_ref(st, r)
    if (offs is None):
        return st
    else:
        fm1 = xa_be_a64_fp_kill_offs(offs, r, st[29])
        return vec_set(vec_set(st, r, None), 29, fm1)

# Kill all `[x29, off] -> reg` entries whose reg bit is set in `mask`, clearing only matching reverse buckets.
# local
# !unique: st: !vec, -> !vec
def xa_be_a64_fp_kill_mask(mask: int, r: int, st: list[Any]) -> list[Any]:
    if al_num_eq(mask, 0):
        return st
    elif al_num_eq((mask & 1), 0):
        return xa_be_a64_fp_kill_mask((mask >> 1), al_wrap((r + 1)), st)
    else:
        return xa_be_a64_fp_kill_mask((mask >> 1), al_wrap((r + 1)), xa_be_a64_fp_kill_reg(r, st))

# Reset active reverse-index buckets indicated by `mask` and clear forward map `st[29]` in place.
# local
# !unique: st: !vec, -> !vec
def xa_be_a64_fp_clear_st(mask: int, r: int, st: list[Any]) -> list[Any]:
    if al_num_eq(mask, 0):
        if al_num_eq(al_len(st[29]), 0):
            return st
        else:
            return vec_set(st, 29, {})
    elif al_num_eq((mask & 1), 0):
        return xa_be_a64_fp_clear_st((mask >> 1), al_wrap((r + 1)), st)
    else:
        return xa_be_a64_fp_clear_st((mask >> 1), al_wrap((r + 1)), vec_set(st, r, None))

# Record `[x29, off] -> r` in forward map `st[29]` and reverse bucket `st[r]` unless already mapped to `r`.
# local
# !unique: st: !vec, -> !vec
def xa_be_a64_fp_put(off: int, r: int, st: list[Any]) -> list[Any]:
    fm = st[29]
    cur = fm.get(off)
    if (numberp(cur) and al_num_eq(cur, r)):
        return st
    else:
        offs = al_vec_ref(st, r)
        return vec_set(vec_set(st, r, cons(off, offs)), 29, map_put(fm, off, r))

# Delete `[x29, off]` from forward map `st[29]` (stale reverse entries self-clean on register kill).
# local
# !unique: st: !vec, -> !vec
def xa_be_a64_fp_del(off: int, st: list[Any]) -> list[Any]:
    fm = st[29]
    if (off in fm):
        return vec_set(st, 29, map_del(fm, off))
    else:
        return st

# Intra-block `[x29, off]` spill/root slot reload forwarding across conditional branches and unreferenced labels (`safe-min <= off < -8`).
# local
# !unique: st: !vec
def xa_be_a64_pp_fwd_fp_loop(xs, refl, safe_min, st: list[Any], rm_mask: int, acc, chg):
    if (xs is None):
        if al_truthy(chg):
            return reverse(acc)
        else:
            return None
    else:
        ins = head(xs)
        op = head(ins)
        r1 = tail(xs)
        if (al_eq(op, sym("lbl")) and (not (refl is None)) and (not (head(tail(ins)) in refl))):
            return xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, st, rm_mask, cons(ins, acc), chg)
        elif (al_eq(op, sym("lbl")) or
            al_eq(op, sym("bl")) or
            al_eq(op, sym("blr")) or
            al_eq(op, sym("svc")) or
            al_eq(op, sym("b")) or
            al_eq(op, sym("b-far")) or
            al_eq(op, sym("ret")) or
            al_eq(op, sym("br")) or
            al_eq(op, sym("brk"))):
            return xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, xa_be_a64_fp_clear_st(rm_mask, 0, st), 0, cons(ins, acc), chg)
        elif ((al_eq(op, sym("ldur-x")) or al_eq(op, sym("ldr-x"))) and
            al_num_eq(nth(2, ins), 29) and
            (nth(3, ins) >= safe_min) and
            (nth(3, ins) < -8) and
            (nth(1, ins) < 29)):
            rd = nth(1, ins)
            off = nth(3, ins)
            fm = st[29]
            hit = (fm.get(off) if (off in fm) else -1)
            if al_num_eq(hit, rd):
                return xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, st, rm_mask, acc, True)
            elif (hit >= 0):
                bit = al_wrap((1 << (rd & 63)))
                st1: list[Any] = (st if al_num_eq((rm_mask & bit), 0) else xa_be_a64_fp_kill_reg(rd, st))  # !unique
                rm1 = (rm_mask & (-1 ^ bit))
                return xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, st1, rm1, cons([sym("mov-rr"), rd, hit], acc), True)
            else:
                bit = al_wrap((1 << (rd & 63)))
                st1: list[Any] = (st if al_num_eq((rm_mask & bit), 0) else xa_be_a64_fp_kill_reg(rd, st))  # !unique
                rm1 = (rm_mask & (-1 ^ bit))
                keep = (al_bool((not al_num_eq(rd, 16))) and al_bool((not al_num_eq(rd, 17))))
                return xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, (xa_be_a64_fp_put(off, rd, st1) if al_truthy(keep) else st1), ((rm1 | bit) if al_truthy(keep) else rm1), cons(ins, acc), chg)
        elif ((al_eq(op, sym("stur-x")) or al_eq(op, sym("str-x"))) and al_num_eq(nth(2, ins), 29)):
            rv = nth(1, ins)
            off = nth(3, ins)
            if (not al_num_eq((off & 7), 0)):
                return xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, xa_be_a64_fp_clear_st(rm_mask, 0, st), 0, cons(ins, acc), chg)
            else:
                st1: list[Any] = xa_be_a64_fp_del(off, st)  # !unique
                ok = (
                    al_bool((off >= safe_min)) and
                    (
                        al_bool((off < -8)) and
                        (al_bool((rv < 29)) and (al_bool((not al_num_eq(rv, 16))) and al_bool((not al_num_eq(rv, 17)))))
                    )
                )
                return xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, (xa_be_a64_fp_put(off, rv, st1) if al_truthy(ok) else st1), ((rm_mask | al_wrap((1 << (rv & 63)))) if al_truthy(ok) else rm_mask), cons(ins, acc), chg)
        elif (al_eq(op, sym("stp-off")) and al_num_eq(nth(3, ins), 29)):
            rt1 = nth(1, ins)
            rt2 = nth(2, ins)
            o1 = al_wrap((nth(4, ins) * 8))
            o2 = al_wrap((o1 + 8))
            st1: list[Any] = xa_be_a64_fp_del(o2, xa_be_a64_fp_del(o1, st))  # !unique
            ok1 = (
                al_bool((o1 >= safe_min)) and
                (
                    al_bool((o1 < -8)) and
                    (
                        al_bool((rt1 < 29)) and
                        (al_bool((not al_num_eq(rt1, 16))) and al_bool((not al_num_eq(rt1, 17))))
                    )
                )
            )
            ok2 = (
                al_bool((o2 >= safe_min)) and
                (
                    al_bool((o2 < -8)) and
                    (
                        al_bool((rt2 < 29)) and
                        (al_bool((not al_num_eq(rt2, 16))) and al_bool((not al_num_eq(rt2, 17))))
                    )
                )
            )
            st2: list[Any] = (xa_be_a64_fp_put(o1, rt1, st1) if al_truthy(ok1) else st1)  # !unique
            rm2 = ((rm_mask | al_wrap((1 << (rt1 & 63)))) if al_truthy(ok1) else rm_mask)
            return xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, (xa_be_a64_fp_put(o2, rt2, st2) if al_truthy(ok2) else st2), ((rm2 | al_wrap((1 << (rt2 & 63)))) if al_truthy(ok2) else rm2), cons(ins, acc), chg)
        elif (al_eq(op, sym("ldp-off")) and al_num_eq(nth(3, ins), 29)):
            rt1 = nth(1, ins)
            rt2 = nth(2, ins)
            o1 = al_wrap((nth(4, ins) * 8))
            o2 = al_wrap((o1 + 8))
            dm = ((al_wrap((1 << (rt1 & 63))) if (rt1 < 29) else 0) | (al_wrap((1 << (rt2 & 63))) if (rt2 < 29) else 0))
            clr = (al_bool(al_num_eq(rt1, 29)) or al_bool(al_num_eq(rt2, 29)))
            hit = (0 if al_truthy(clr) else (rm_mask & dm))
            st1: list[Any] = (xa_be_a64_fp_clear_st(rm_mask, 0, st) if al_truthy(clr) else (st if al_num_eq(hit, 0) else xa_be_a64_fp_kill_mask(hit, 0, st)))  # !unique
            rm1 = (0 if al_truthy(clr) else (rm_mask & (-1 ^ hit)))
            ok1 = (
                al_bool((o1 >= safe_min)) and
                (
                    al_bool((o1 < -8)) and
                    (
                        al_bool((rt1 < 29)) and
                        (al_bool((not al_num_eq(rt1, 16))) and al_bool((not al_num_eq(rt1, 17))))
                    )
                )
            )
            ok2 = (
                al_bool((o2 >= safe_min)) and
                (
                    al_bool((o2 < -8)) and
                    (
                        al_bool((rt2 < 29)) and
                        (al_bool((not al_num_eq(rt2, 16))) and al_bool((not al_num_eq(rt2, 17))))
                    )
                )
            )
            st2: list[Any] = (xa_be_a64_fp_put(o1, rt1, st1) if al_truthy(ok1) else st1)  # !unique
            rm2 = ((rm1 | al_wrap((1 << (rt1 & 63)))) if al_truthy(ok1) else rm1)
            return xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, (xa_be_a64_fp_put(o2, rt2, st2) if al_truthy(ok2) else st2), ((rm2 | al_wrap((1 << (rt2 & 63)))) if al_truthy(ok2) else rm2), cons(ins, acc), chg)
        elif al_num_eq(rm_mask, 0):
            return xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, st, 0, cons(ins, acc), chg)
        elif ((al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("stur-x")) or al_equal(__xar_k, sym("str-x")) or al_equal(__xar_k, sym("stur-w")) or al_equal(__xar_k, sym("str-w")) or al_equal(__xar_k, sym("stur-h")) or al_equal(__xar_k, sym("str-h")) or al_equal(__xar_k, sym("stur-b")) or al_equal(__xar_k, sym("str-b")) or al_equal(__xar_k, sym("stur-d")) or al_equal(__xar_k, sym("str-d")) or al_equal(__xar_k, sym("stur-s")) or al_equal(__xar_k, sym("str-s")) or al_equal(__xar_k, sym("stur-q")) or al_equal(__xar_k, sym("str-q")) or al_equal(__xar_k, sym("str-rx")) or al_equal(__xar_k, sym("str-rw")) or al_equal(__xar_k, sym("str-rh")) or al_equal(__xar_k, sym("str-rb")) or al_equal(__xar_k, sym("str-rd")) or al_equal(__xar_k, sym("str-rs")) or al_equal(__xar_k, sym("str-rq")) or al_equal(__xar_k, sym("stlr-x")) or al_equal(__xar_k, sym("stlr-w")) or al_equal(__xar_k, sym("stlr-h")) or al_equal(__xar_k, sym("stlr-b")) else None))(op)) and
                (al_num_eq(nth(2, ins), 29) or al_num_eq(nth(2, ins), 31))) or
            (al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("stp-off")) or al_equal(__xar_k, sym("stp-d-off")) or al_equal(__xar_k, sym("stp-q-off")) or al_equal(__xar_k, sym("stp-pre")) or al_equal(__xar_k, sym("ldp-post")) else None))(op)) and
                (al_num_eq(nth(3, ins), 29) or al_num_eq(nth(3, ins), 31))) or
            al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("stlxr-x")) or al_equal(__xar_k, sym("stlxr-w")) or al_equal(__xar_k, sym("stlxr-h")) or al_equal(__xar_k, sym("stlxr-b")) or al_equal(__xar_k, sym("casal-x")) or al_equal(__xar_k, sym("casal-w")) or al_equal(__xar_k, sym("casal-h")) or al_equal(__xar_k, sym("casal-b")) or al_equal(__xar_k, sym("ldaddal-x")) or al_equal(__xar_k, sym("ldaddal-w")) or al_equal(__xar_k, sym("ldaddal-h")) or al_equal(__xar_k, sym("ldaddal-b")) or al_equal(__xar_k, sym("swpal-x")) or al_equal(__xar_k, sym("swpal-w")) or al_equal(__xar_k, sym("swpal-h")) or al_equal(__xar_k, sym("swpal-b")) or al_equal(__xar_k, sym("ldsetal-x")) or al_equal(__xar_k, sym("ldsetal-w")) or al_equal(__xar_k, sym("ldclral-x")) or al_equal(__xar_k, sym("ldclral-w")) or al_equal(__xar_k, sym("adr-str-x")) else None))(op))):
            return xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, xa_be_a64_fp_clear_st(rm_mask, 0, st), 0, cons(ins, acc), chg)
        else:
            ud = xa_be_a64_peep_live_ud(ins, 0, 0, None)
            dm0 = (ud >> 29)
            dm = (
                (dm0 | al_wrap((1 << (nth(1, ins) & 63))))
                if (al_eq(op, sym("movk")) and (nth(1, ins) < 29))
                else dm0
            )
            clr = (
                True
                if al_num_eq(ud, 536870911)
                else (
                    al_equal(nth(1, ins), 29)
                    if al_truthy((True if al_eq(op, sym("movk")) else xa_be_a64_peep_single_gpr_def_p(op)))
                    else None
                )
            )
            hit = (0 if al_truthy(clr) else (rm_mask & dm))
            st1: list[Any] = (xa_be_a64_fp_clear_st(rm_mask, 0, st) if al_truthy(clr) else (st if al_num_eq(hit, 0) else xa_be_a64_fp_kill_mask(hit, 0, st)))  # !unique
            rm1 = (0 if al_truthy(clr) else (rm_mask & (-1 ^ hit)))
            return xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, st1, rm1, cons(ins, acc), chg)

# Run intra-block `[x29, off]` frame reload forwarding when `safe-min < -8` (returns `xs` eq-identical if unchanged).
def xa_be_a64_pp_fwd_fp_reloads(xs, safe_min):
    if (safe_min >= -8):
        return xs
    else:
        r = xa_be_a64_pp_fwd_fp_loop(xs, xa_be_a64_pp_ref_lbls(xs, {}), safe_min, vec_set(xa_air_mk_vec_fill(30, None), 29, {}), 0, None, None)
        if (r is None):
            return xs
        else:
            return r

# True when `op` is an AArch64 register-offset load or store `(op rt rn rm sbit)`.
def xa_be_a64_lh_regoff_op_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("ldr-rx")) or al_equal(__xar_case_k, sym("ldr-rw")) or al_equal(__xar_case_k, sym("ldrsw-rx")) or al_equal(__xar_case_k, sym("ldr-rh")) or al_equal(__xar_case_k, sym("ldrsh-rx")) or al_equal(__xar_case_k, sym("ldr-rb")) or al_equal(__xar_case_k, sym("ldrsb-rx")) or al_equal(__xar_case_k, sym("ldr-rd")) or al_equal(__xar_case_k, sym("ldr-rs")) or al_equal(__xar_case_k, sym("ldr-rq")) or al_equal(__xar_case_k, sym("str-rx")) or al_equal(__xar_case_k, sym("str-rw")) or al_equal(__xar_case_k, sym("str-rh")) or al_equal(__xar_case_k, sym("str-rb")) or al_equal(__xar_case_k, sym("str-rd")) or al_equal(__xar_case_k, sym("str-rs")) or al_equal(__xar_case_k, sym("str-rq")):
        return True
    else:
        return None

# True when `op` is a register-offset store (reads `rt` as well as `rn` and `rm`).
def xa_be_a64_lh_regoff_st_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("str-rx")) or al_equal(__xar_case_k, sym("str-rw")) or al_equal(__xar_case_k, sym("str-rh")) or al_equal(__xar_case_k, sym("str-rb")) or al_equal(__xar_case_k, sym("str-rd")) or al_equal(__xar_case_k, sym("str-rs")) or al_equal(__xar_case_k, sym("str-rq")):
        return True
    else:
        return None

# Local jump target of any direct branch (`b`/`b-far` and every conditional or `-far` form), or nil.
# Unlike `xa-be-a64-peep-br-tgt`, unconditional jumps count, so a cold path re-entering a loop is seen.
def xa_be_a64_lh_jmp_tgt(ins):
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("b-far")):
        return head(tail(ins))
    elif al_equal(__xar_case_k, sym("bcond")) or al_equal(__xar_case_k, sym("bcond-far")) or al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbnz")) or al_equal(__xar_case_k, sym("cbz-far")) or al_equal(__xar_case_k, sym("cbnz-far")):
        return nth(2, ins)
    elif al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbnz")) or al_equal(__xar_case_k, sym("tbz-far")) or al_equal(__xar_case_k, sym("tbnz-far")):
        return nth(3, ins)
    else:
        return None

# Index labels (`lbl -> idx`) and jump target counts (`lbl -> count`) across IR vector `v`.
# local
def xa_be_a64_lh_index(v, i: int, n: int, lpos, jcnt):
    if (i >= n):
        return cons(lpos, jcnt)
    else:
        ins = al_vec_ref(v, i)
        op = head(ins)
        if al_eq(op, sym("lbl")):
            return xa_be_a64_lh_index(v, al_wrap((i + 1)), n, map_put(lpos, head(tail(ins)), i), jcnt)
        else:
            tgt = xa_be_a64_lh_jmp_tgt(ins)
            if (not (tgt is None)):
                return xa_be_a64_lh_index(v, al_wrap((i + 1)), n, lpos, map_put(jcnt, tgt, al_wrap(((jcnt.get(tgt) if (tgt in jcnt) else 0) + 1))))
            else:
                return xa_be_a64_lh_index(v, al_wrap((i + 1)), n, lpos, jcnt)

# Return live-in GPR bitmask at label `lbl` using `lbl-m` and `lin-m` (dense `i64-vec` or map), failing closed to all-live.
def xa_be_a64_lh_live_at(lbl, lbl_m, lin_m):
    if (not (lbl in lbl_m)):
        return 536870911
    else:
        bid = lbl_m.get(lbl)
        if (not mapp(lin_m)):
            if ((bid >= 0) and (bid < al_len(lin_m))):
                return al_vec_ref(lin_m, bid)
            else:
                return 536870911
        elif (bid in lin_m):
            return lin_m.get(bid)
        else:
            return 536870911

# Public entry to `xa-be-a64-lh-index` for cold-diamond segment base hoisting.
def xa_be_a64_lh_index_pub(v, i, n, lpos, jcnt):
    return xa_be_a64_lh_index(v, i, n, lpos, jcnt)

# Partition `[h..be]` into basic blocks and return `(cons p2b cyc-blks)` where `cyc-blks` is the set of block ids
# in `[h..be]` that can reach any branch targeting `hlbl`, or nil if `[h..be]` exceeds 64 blocks.
# local
def xa_be_a64_lh_split_slice(v, i: int, be: int, bid: int, bstart: int, p2b, bends):
    if (bid > 64):
        return None
    elif (i > be):
        if (bstart <= be):
            return cons(p2b, map_put(bends, bid, cons(bstart, be)))
        else:
            return cons(p2b, bends)
    else:
        op = head(al_vec_ref(v, i))
        is_lbl = al_eq(op, sym("lbl"))
        is_end = (lambda __xar_k: (True if al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("bcond-far")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbz-far")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("cbnz-far")) or al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbz-far")) or al_equal(__xar_k, sym("tbnz")) or al_equal(__xar_k, sym("tbnz-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(op)
        if (al_truthy(is_lbl) and (i > bstart)):
            return xa_be_a64_lh_split_slice(v, i, be, al_wrap((bid + 1)), i, p2b, map_put(bends, bid, cons(bstart, al_wrap((i - 1)))))
        elif al_truthy(is_end):
            return xa_be_a64_lh_split_slice(v, al_wrap((i + 1)), be, al_wrap((bid + 1)), al_wrap((i + 1)), map_put(p2b, i, bid), map_put(bends, bid, cons(bstart, i)))
        else:
            return xa_be_a64_lh_split_slice(v, al_wrap((i + 1)), be, bid, bstart, map_put(p2b, i, bid), bends)

# Build reverse intra-slice CFG edges `preds-m` (`tbid -> list of pred bids`) and seed worklist of blocks targeting `hlbl`.
# local
def xa_be_a64_lh_slice_preds(v, bid: int, nb: int, h: int, be: int, hlbl, lpos, p2b, bends, preds_m, wl):
    if (bid >= nb):
        return cons(preds_m, wl)
    else:
        rg = bends.get(bid)
        e = tail(rg)
        ins = al_vec_ref(v, e)
        op = head(ins)
        uncond = (lambda __xar_k: (True if al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(op)
        p1 = (
            map_put(preds_m, al_wrap((bid + 1)), cons(bid, (preds_m.get(al_wrap((bid + 1))) if (al_wrap((bid + 1)) in preds_m) else None)))
            if ((not al_truthy(uncond)) and (al_wrap((bid + 1)) < nb))
            else preds_m
        )
        tgt = xa_be_a64_lh_jmp_tgt(ins)
        tpos = (lpos.get(tgt) if ((not (tgt is None)) and (tgt in lpos)) else -1)
        in_t = (al_bool((tpos >= h)) and al_bool((tpos <= be)))
        p2 = (
            (lambda tb: map_put(p1, tb, cons(bid, (p1.get(tb) if (tb in p1) else None))))(p2b.get(tpos))
            if al_truthy(in_t)
            else p1
        )
        wl1 = (cons(bid, wl) if al_equal(tgt, hlbl) else wl)
        return xa_be_a64_lh_slice_preds(v, al_wrap((bid + 1)), nb, h, be, hlbl, lpos, p2b, bends, p2, wl1)

# Backward BFS over intra-slice predecessors returning set of block ids that can reach a backedge to `hlbl`.
# local
def xa_be_a64_lh_cyc_bfs(wl, preds_m, seen):
    if (wl is None):
        return seen
    else:
        b = head(wl)
        if (b in seen):
            return xa_be_a64_lh_cyc_bfs(tail(wl), preds_m, seen)
        else:
            return xa_be_a64_lh_cyc_bfs(xa_append_fast((preds_m.get(b) if (b in preds_m) else None), tail(wl)), preds_m, map_put(seen, b, True))

# Compute `(cons p2b cyc-blks)` for `[h..be]` so early-exit-only `ret` blocks do not poison loop-cycle `def-m`.
# local
def xa_be_a64_lh_cycle_info(v, h: int, be: int, hlbl, lpos):
    sp = xa_be_a64_lh_split_slice(v, h, be, 0, h, {}, {})
    if (sp is None):
        return None
    else:
        p2b = head(sp)
        bends = tail(sp)
        nb = al_len(bends)
        pr = xa_be_a64_lh_slice_preds(v, 0, nb, h, be, hlbl, lpos, p2b, bends, {}, None)
        return cons(p2b, xa_be_a64_lh_cyc_bfs(tail(pr), head(pr), {}))

# True when every label in `llist` receives 100% of its jumps from inside `[h..be]`, except optional `ex-lbl` which has +1.
# local
def xa_be_a64_lh_entries_ok_p(llist, jcnt, in_jcnt, ex_lbl):
    if (llist is None):
        return True
    elif al_truthy((
        lambda l:
            (
                lambda tot:
                    (
                        lambda in_:
                            (
                                lambda want:
                                    al_bool(al_num_eq(tot, want))
                            )((al_wrap((in_ + 1)) if ((not (ex_lbl is None)) and al_equal(l, ex_lbl)) else in_))
                    )((in_jcnt.get(l) if (l in in_jcnt) else 0))
            )((jcnt.get(l) if (l in jcnt) else 0))
    )(head(llist))):
        return xa_be_a64_lh_entries_ok_p(tail(llist), jcnt, in_jcnt, ex_lbl)
    else:
        return None

# Find the unique jump index in `xs` outside `[h..be]`, or -1.
# local
def xa_be_a64_lh_find_out_jsrc(xs, h: int, be: int, found: int):
    if (xs is None):
        return found
    else:
        p = head(xs)
        if ((p >= h) and (p <= be)):
            return xa_be_a64_lh_find_out_jsrc(tail(xs), h, be, found)
        elif (found >= 0):
            return -1
        else:
            return xa_be_a64_lh_find_out_jsrc(tail(xs), h, be, p)

# Scan natural loop slice `v[h..be]`: verify call-free, allow early-exit `ret` blocks outside the cycle,
# verify single-entry (fallthrough, rotated `b L_test`, single outside jump, or pure cold diamonds),
# and return `(list def-m touch-m exit-live cands)` (using `all-def-m` whenever the cold-diamond fallback is taken).
# local
def xa_be_a64_lh_scan_loop(v, i: int, h: int, be: int, n: int, lpos, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, p2b, cyc_m, ex_lbl, allow_cd, def_m: int, all_def_m: int, tch_m: int, ex_m: int, in_jcnt, llist, cands):
    if (i > be):
        if (not pairp(cands)):
            return None
        elif al_truthy(xa_be_a64_lh_entries_ok_p(llist, jcnt, in_jcnt, ex_lbl)):
            return [def_m, tch_m, ex_m, cands]
        elif al_truthy(allow_cd):
            cd = xa_be_a64_lh_check_entries(v, llist, n, h, be, jcnt, jsrc, lbl_m, lin_m, 0, 0, 0)
            if (cd is None):
                return None
            else:
                return [(all_def_m | nth(1, cd)), (tch_m | (nth(0, cd) | nth(1, cd))), (ex_m | nth(2, cd)), cands]
        else:
            return None
    else:
        ins = al_vec_ref(v, i)
        op = head(ins)
        in_cyc = al_bool((p2b.get(i) in cyc_m))
        if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) or al_equal(__xar_k, sym("svc")) or al_equal(__xar_k, sym("brk")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("adr-lbl")) or al_equal(__xar_k, sym("adr-lbl-add")) or al_equal(__xar_k, sym("adr-ldr-x")) or al_equal(__xar_k, sym("adr-str-x")) or al_equal(__xar_k, sym("b-far")) else None))(op)):
            return None
        elif al_eq(op, sym("ret")):
            if al_truthy(in_cyc):
                return None
            else:
                rl = (1 if (al_truthy(single_ret_p) and (not al_truthy(raw_mv_p))) else 255)
                return xa_be_a64_lh_scan_loop(v, al_wrap((i + 1)), h, be, n, lpos, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, p2b, cyc_m, ex_lbl, allow_cd, def_m, all_def_m, tch_m, (ex_m | rl), in_jcnt, llist, cands)
        else:
            ud = xa_be_a64_peep_live_ud(ins, 0, 0, None)
            u = (ud & 536870911)
            d0 = (ud >> 29)
            d = (
                (d0 | al_wrap((1 << (nth(1, ins) & 63))))
                if (al_eq(op, sym("movk")) and (nth(1, ins) < 29))
                else d0
            )
            if al_num_eq(ud, 536870911):
                return None
            else:
                dm1 = ((def_m | d) if al_truthy(in_cyc) else def_m)
                adm1 = (all_def_m | d)
                tm1 = (tch_m | (u | d))
                ll1 = (cons(head(tail(ins)), llist) if al_eq(op, sym("lbl")) else llist)
                tgt = xa_be_a64_lh_jmp_tgt(ins)
                tpos = (lpos.get(tgt) if ((not (tgt is None)) and (tgt in lpos)) else -1)
                in_tgt = (al_bool((tpos >= h)) and al_bool((tpos <= be)))
                ij1 = (
                    map_put(in_jcnt, tgt, al_wrap(((in_jcnt.get(tgt) if (tgt in in_jcnt) else 0) + 1)))
                    if al_truthy(in_tgt)
                    else in_jcnt
                )
                ex1 = (
                    (ex_m | xa_be_a64_lh_live_at(tgt, lbl_m, lin_m))
                    if ((not (tgt is None)) and (not al_truthy(in_tgt)))
                    else ex_m
                )
                c1 = (
                    cons([i, op, nth(2, ins), nth(3, ins)], cands)
                    if (al_truthy(in_cyc) and
                        (al_eq(op, sym("add-i")) or al_eq(op, sym("sub-i"))) and
                        al_equal(nth(1, ins), 16) and
                        (nth(2, ins) < 29) and
                        (not al_num_eq(nth(2, ins), 16)) and
                        (not al_num_eq(nth(2, ins), 17)) and
                        (i < be) and
                        al_truthy((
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
                                                                    (
                                                                        lambda t16:
                                                                            xa_be_a64_pp_dead_after_p(
                                                                                16,
                                                                                t16,
                                                                                lbl_m,
                                                                                lin_m,
                                                                                call_use_m,
                                                                                single_ret_p,
                                                                                single_ret_p,
                                                                                raw_mv_p,
                                                                                128
                                                                            )
                                                                    )(xa_air_opt_lv_vec_to_list(v, p2, e2, None))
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
                        )(al_vec_ref(v, al_wrap((i + 1))))))
                    else cands
                )
                return xa_be_a64_lh_scan_loop(v, al_wrap((i + 1)), h, be, n, lpos, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, p2b, cyc_m, ex_lbl, allow_cd, dm1, adm1, tm1, ex1, ij1, ll1, c1)

# Build `(key -> reg)` and preheader insns for loop-invariant `(op base disp)` pairs using dead caller-saved GPRs.
# local
def xa_be_a64_lh_assign(cands, def_m, h_lin, busy_m, tail_2, jtail, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, r: int, lim: int, km, pins):
    if ((cands is None) or (lim <= 0) or (r >= 16)):
        return cons(km, reverse(pins))
    else:
        c = head(cands)
        op = nth(1, c)
        base = nth(2, c)
        disp = nth(3, c)
        k = (("+" if al_eq(op, sym("add-i")) else "-") + (str(base) + (":" + str(disp))))
        if ((not al_num_eq((def_m & al_wrap((1 << (base & 63)))), 0)) or
            al_num_eq((h_lin & al_wrap((1 << (base & 63)))), 0) or
            (k in km)):
            return xa_be_a64_lh_assign(tail(cands), def_m, h_lin, busy_m, tail_2, jtail, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, r, lim, km, pins)
        else:
            fr = xa_be_a64_lh_find_free(r, busy_m, tail_2, jtail, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)
            if (fr < 0):
                return cons(km, reverse(pins))
            else:
                return xa_be_a64_lh_assign(tail(cands), def_m, h_lin, (busy_m | al_wrap((1 << (fr & 63)))), tail_2, jtail, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, al_wrap((fr + 1)), al_wrap((lim - 1)), map_put(km, k, fr), cons([op, fr, base, disp], pins))

# Find next free caller-saved GPR `r in [r0..15]` not in `busy-m` and proven dead at loop fallthrough `tail` and `jtail`.
# local
def xa_be_a64_lh_find_free(r: int, busy_m: int, tail_2, jtail, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p):
    if (r >= 16):
        return -1
    elif (al_num_eq((busy_m & al_wrap((1 << (r & 63)))), 0) and
        ((tail_2 is None) or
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
            ))) and
        ((jtail is None) or
            al_truthy(xa_be_a64_pp_dead_after_p(
                r,
                jtail,
                lbl_m,
                lin_m,
                call_use_m,
                single_ret_p,
                single_ret_p,
                raw_mv_p,
                32
            )))):
        return r
    else:
        return xa_be_a64_lh_find_free(al_wrap((r + 1)), busy_m, tail_2, jtail, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)

# Record `(cand-pos -> hoisted-reg)` entries in `rw-m` for all candidates whose key was assigned in `km`.
# local
def xa_be_a64_lh_record_rw(cands, km, rw_m):
    if (cands is None):
        return rw_m
    else:
        c = head(cands)
        k = (("+" if al_eq(nth(1, c), sym("add-i")) else "-") + (str(nth(2, c)) + (":" + str(nth(3, c)))))
        return xa_be_a64_lh_record_rw(tail(cands), km, (map_put(rw_m, nth(0, c), km.get(k)) if (k in km) else rw_m))

# Classify loop entry shape for header `i` (`(lbl lbl)`) with backedge `be`: returns `(list ins-pos entry-lbl ex-lbl allow-cd jpos)` or nil.
# local
def xa_be_a64_lh_entry_plan(v, i: int, be: int, min_pos: int, lbl, lpos, jsrc):
    prev = al_vec_ref(v, al_wrap((i - 1)))
    pop = head(prev)
    prev_uncond = (lambda __xar_k: (True if al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(pop)
    if (not al_truthy(prev_uncond)):
        return [i, lbl, None, True, -1]
    elif (al_eq(pop, sym("b")) and
        (head(tail(prev)) in lpos) and
        al_truthy((lambda tp: (al_bool((tp > i)) and al_bool((tp <= be))))(lpos.get(head(tail(prev))))) and
        (al_wrap((i - 1)) >= min_pos)):
        return [al_wrap((i - 1)), head(tail(prev)), head(tail(prev)), None, -1]
    else:
        jp = (xa_be_a64_lh_find_out_jsrc(jsrc.get(lbl), i, be, -1) if (lbl in jsrc) else -1)
        if ((jp >= min_pos) and (jp < i)):
            return [jp, lbl, lbl, None, jp]
        else:
            return None

# Find the maximum backedge jump index `p > h` from pre-indexed jump source list `xs`, or -1 in O(deg(lbl)).
# local
def xa_be_a64_lh_max_be(xs, h: int, best: int):
    if (xs is None):
        return best
    else:
        p = head(xs)
        return xa_be_a64_lh_max_be(tail(xs), h, (p if ((p > h) and (p > best)) else best))

# Walk AArch64 IR vector `v`, planning hoisted `(ins-pos -> pins)` and `(cand-pos -> reg)` rewrites for single-entry loops.
# local
def xa_be_a64_lh_walk(v, i: int, n: int, min_pos: int, lpos, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, pre_m, rw_m):
    if (i >= n):
        return cons(pre_m, rw_m)
    else:
        ins = al_vec_ref(v, i)
        op = head(ins)
        if (al_eq(op, sym("lbl")) and (i > 0) and (head(tail(ins)) in jcnt)):
            lbl = head(tail(ins))
            be = (xa_be_a64_lh_max_be(jsrc.get(lbl), i, -1) if (lbl in jsrc) else -1)
            ep = (xa_be_a64_lh_entry_plan(v, i, be, min_pos, lbl, lpos, jsrc) if (be > i) else None)
            ci = (None if (ep is None) else xa_be_a64_lh_cycle_info(v, i, be, lbl, lpos))
            sc = (
                None
                if (ci is None)
                else xa_be_a64_lh_scan_loop(v, i, i, be, n, lpos, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, head(ci), tail(ci), nth(2, ep), nth(3, ep), 0, 0, 0, 0, {}, None, None)
            )
            if (sc is None):
                return xa_be_a64_lh_walk(v, al_wrap((i + 1)), n, min_pos, lpos, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, pre_m, rw_m)
            else:
                ins_pos = nth(0, ep)
                entry_lbl = nth(1, ep)
                jpos = nth(4, ep)
                def_m = nth(0, sc)
                tch_m = nth(1, sc)
                ex_m = nth(2, sc)
                cands = nth(3, sc)
                h_lin = xa_be_a64_lh_live_at(entry_lbl, lbl_m, lin_m)
                ju = ((xa_be_a64_peep_live_ud(al_vec_ref(v, jpos), 0, 0, None) & 536870911) if (jpos >= 0) else 0)
                busy_m = (h_lin | (tch_m | (ex_m | ju)))
                ft_p = al_bool((not al_eq(head(al_vec_ref(v, be)), sym("b"))))
                tail_2 = (
                    xa_air_opt_lv_vec_to_list(
                        v,
                        al_wrap((be + 1)),
                        (al_wrap((be + 36)) if (al_wrap((be + 36)) < n) else n),
                        None
                    )
                    if (al_truthy(ft_p) and (al_wrap((be + 1)) < n))
                    else None
                )
                jtail = (
                    xa_air_opt_lv_vec_to_list(
                        v,
                        al_wrap((jpos + 1)),
                        (al_wrap((jpos + 36)) if (al_wrap((jpos + 36)) < n) else n),
                        None
                    )
                    if ((jpos >= 0) and (not al_eq(head(al_vec_ref(v, jpos)), sym("b"))) and (al_wrap((jpos + 1)) < n))
                    else None
                )
                as_ = xa_be_a64_lh_assign(reverse(cands), def_m, h_lin, busy_m, tail_2, jtail, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, 0, 4, {}, None)
                km = head(as_)
                pins = tail(as_)
                if ((pins is None) or (ins_pos in pre_m)):
                    return xa_be_a64_lh_walk(v, al_wrap((i + 1)), n, min_pos, lpos, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, pre_m, rw_m)
                else:
                    return xa_be_a64_lh_walk(v, al_wrap((be + 1)), n, al_wrap((be + 1)), lpos, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, map_put(pre_m, ins_pos, pins), xa_be_a64_lh_record_rw(cands, km, rw_m))
        else:
            return xa_be_a64_lh_walk(v, al_wrap((i + 1)), n, min_pos, lpos, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, pre_m, rw_m)

# Emit rewritten AArch64 IR inserting hoisted `pre-m[i]` insns before `v[i]` and rewriting `rw-m[i]` loads/stores.
# local
def xa_be_a64_lh_apply(v, i: int, n: int, pre_m, rw_m, acc):
    if (i >= n):
        return reverse(acc)
    else:
        acc1 = (xa_rev_prepend(pre_m.get(i), acc) if (i in pre_m) else acc)
        if ((i in rw_m) and (al_wrap((i + 1)) < n)):
            nx = al_vec_ref(v, al_wrap((i + 1)))
            return xa_be_a64_lh_apply(v, al_wrap((i + 2)), n, pre_m, rw_m, cons([head(nx), nth(1, nx), rw_m.get(i), nth(3, nx), nth(4, nx)], acc1))
        else:
            return xa_be_a64_lh_apply(v, al_wrap((i + 1)), n, pre_m, rw_m, cons(al_vec_ref(v, i), acc1))

# Hoist loop-invariant `(add-i/sub-i 16 base disp)` out of call-free single-entry AArch64 loops into dead caller-saved GPRs.
def xa_be_a64_pp_hoist_base_off(ir, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p):
    v = xa_air_list_to_vec(ir)
    n = al_len(v)
    if (n < 6):
        return ir
    else:
        ix = xa_be_a64_lh_index(v, 0, n, {}, {})
        jsrc = xa_be_a64_cd_jsrc(v, 0, n, {})
        pl = xa_be_a64_lh_walk(v, 0, n, 0, head(ix), tail(ix), jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, {}, {})
        if al_num_eq(al_len(head(pl)), 0):
            return ir
        else:
            return xa_be_a64_lh_apply(v, 0, n, head(pl), tail(pl), None)

# Scan call-free function `v[0..n)` for `(add-i/sub-i 16 base disp); (ldr/str-r* ... 16 ...)` on incoming arg `base < 8`.
# Returns `(list tch-m first-def-m last-use-m cnt-m pos-m cands)` or nil if any non-trap call/indirect-branch exists.
# local
def xa_be_a64_ab_scan(v, i: int, n: int, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, tch_m: int, fdef, luse, cnt_m, pos_m, cands):
    if (i >= n):
        if pairp(cands):
            return [tch_m, fdef, luse, cnt_m, pos_m, cands]
        else:
            return None
    else:
        ins = al_vec_ref(v, i)
        op = head(ins)
        if (al_eq(op, sym("blr")) or
            al_eq(op, sym("svc")) or
            al_eq(op, sym("br")) or
            (al_eq(op, sym("bl")) and (not al_truthy(xa_be_a64_compact_exit_trap_p(head(tail(ins))))))):
            return None
        else:
            ud = xa_be_a64_peep_live_ud(ins, 0, 0, None)
            u = (ud & 536870911)
            d0 = (ud >> 29)
            d = (
                (d0 | al_wrap((1 << (nth(1, ins) & 63))))
                if (al_eq(op, sym("movk")) and (nth(1, ins) < 29))
                else d0
            )
            if al_num_eq(ud, 536870911):
                return None
            else:
                tm1 = (tch_m | (u | d))
                fd1 = xa_be_a64_ab_rec_fdef(0, d, i, fdef)
                hit = (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            lambda p2:
                                                (
                                                    lambda e2:
                                                        (
                                                            lambda t16:
                                                                xa_be_a64_pp_dead_after_p(
                                                                    16,
                                                                    t16,
                                                                    lbl_m,
                                                                    lin_m,
                                                                    call_use_m,
                                                                    single_ret_p,
                                                                    single_ret_p,
                                                                    raw_mv_p,
                                                                    128
                                                                )
                                                        )(xa_air_opt_lv_vec_to_list(v, p2, e2, None))
                                                )((al_wrap((p2 + 130)) if (al_wrap((p2 + 130)) < n) else n))
                                        )(al_wrap((i + 2)))
                                        if al_truthy((
                                            lambda nx:
                                                (
                                                    (
                                                        al_equal(nth(2, nx), 16) and
                                                        (
                                                            al_bool((not al_equal(nth(3, nx), 16))) and
                                                            (
                                                                al_bool((not al_truthy(xa_be_a64_lh_regoff_st_p(head(nx))))) or
                                                                al_bool((not al_equal(nth(1, nx), 16)))
                                                            )
                                                        )
                                                    )
                                                    if al_truthy(xa_be_a64_lh_regoff_op_p(head(nx)))
                                                    else None
                                                )
                                        )(al_vec_ref(v, al_wrap((i + 1)))))
                                        else None
                                    )
                                    if (al_wrap((i + 1)) < n)
                                    else None
                                )
                                if (nth(2, ins) < 8)
                                else None
                            )
                            if (nth(2, ins) >= 0)
                            else None
                        )
                        if al_equal(nth(1, ins), 16)
                        else None
                    )
                    if (al_eq(op, sym("add-i")) or al_eq(op, sym("sub-i")))
                    else None
                )
                k = (
                    (("+" if al_eq(op, sym("add-i")) else "-") + (str(nth(2, ins)) + (":" + str(nth(3, ins)))))
                    if al_truthy(hit)
                    else None
                )
                lu1 = (map_put(luse, nth(2, ins), i) if al_truthy(hit) else luse)
                cm1 = (
                    map_put(cnt_m, k, al_wrap(((cnt_m.get(k) if (k in cnt_m) else 0) + 1)))
                    if al_truthy(hit)
                    else cnt_m
                )
                pm1 = (map_put(pos_m, i, k) if al_truthy(hit) else pos_m)
                c1 = (
                    cons([k, op, nth(2, ins), nth(3, ins)], cands)
                    if (al_truthy(hit) and al_num_eq(cm1.get(k), 2))
                    else cands
                )
                return xa_be_a64_ab_scan(v, al_wrap((i + 1)), n, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, tm1, fd1, lu1, cm1, pm1, c1)

# Record first write index `i` for every arg register `0..7` present in def-mask `d`.
# local
def xa_be_a64_ab_rec_fdef(r: int, d: int, i: int, fdef):
    if (r >= 8):
        return fdef
    elif ((not al_num_eq((d & al_wrap((1 << (r & 63)))), 0)) and (not (r in fdef))):
        return xa_be_a64_ab_rec_fdef(al_wrap((r + 1)), d, i, map_put(fdef, r, i))
    else:
        return xa_be_a64_ab_rec_fdef(al_wrap((r + 1)), d, i, fdef)

# True when no branch at index `>= cut` in `v[cut..n)` targets any label at index `< cut`.
# local
def xa_be_a64_ab_no_backedge_p(v, i: int, n: int, cut: int, lpos):
    if (i >= n):
        return True
    else:
        tgt = xa_be_a64_lh_jmp_tgt(al_vec_ref(v, i))
        if ((not (tgt is None)) and (tgt in lpos) and (lpos.get(tgt) < cut)):
            return None
        else:
            return xa_be_a64_ab_no_backedge_p(v, al_wrap((i + 1)), n, cut, lpos)

# Insertion index right after entry label (and optional 3-insn stack-check prologue), only for frameless entries.
# local
def xa_be_a64_ab_ins_pos(v, n: int):
    p = (4 if ((n >= 5) and
        al_eq(head(v[0]), sym("lbl")) and
        al_eq(head(v[1]), sym("ldr-x")) and
        al_equal(nth(1, v[1]), 16) and
        al_equal(nth(2, v[1]), 28) and
        al_eq(head(v[2]), sym("cmp-sp")) and
        al_eq(head(v[3]), sym("bcond"))) else (1 if ((n >= 2) and al_eq(head(v[0]), sym("lbl"))) else -1))
    if ((p >= 0) and
        (not al_eq(head(al_vec_ref(v, p)), sym("stp-pre"))) and
        (not al_eq(head(al_vec_ref(v, p)), sym("sub-i")))):
        return p
    else:
        return -1

# Assign free AAPCS64 temporary GPRs `x9..x15` to repeated unmodified arg-base pairs `(op base disp)`.
# local
def xa_be_a64_ab_assign(cands, tch_m: int, fdef, luse, v, n: int, lpos, r: int, km, pins):
    if ((cands is None) or (r >= 16)):
        return cons(km, reverse(pins))
    elif (not al_num_eq((tch_m & al_wrap((1 << (r & 63)))), 0)):
        return xa_be_a64_ab_assign(cands, tch_m, fdef, luse, v, n, lpos, al_wrap((r + 1)), km, pins)
    else:
        c = head(cands)
        k = nth(0, c)
        op = nth(1, c)
        base = nth(2, c)
        disp = nth(3, c)
        fd = (fdef.get(base) if (base in fdef) else n)
        lu = (luse.get(base) if (base in luse) else -1)
        ok = ((True if (fd >= n) else xa_be_a64_ab_no_backedge_p(v, fd, n, fd, lpos)) if (fd > lu) else None)
        if (not al_truthy(ok)):
            return xa_be_a64_ab_assign(tail(cands), tch_m, fdef, luse, v, n, lpos, r, km, pins)
        else:
            return xa_be_a64_ab_assign(tail(cands), (tch_m | al_wrap((1 << (r & 63)))), fdef, luse, v, n, lpos, al_wrap((r + 1)), map_put(km, k, r), cons([op, r, base, disp], pins))

# Emit rewritten call-free function `v[0..n)` inserting hoisted `pins` at `ins-pos` and replacing `pos-m` uses.
# local
def xa_be_a64_ab_emit(v, i: int, n: int, ins_pos: int, pins, km, pos_m, acc):
    if (i >= n):
        return reverse(acc)
    else:
        a0 = (xa_rev_prepend(pins, acc) if al_num_eq(i, ins_pos) else acc)
        if ((i in pos_m) and (pos_m.get(i) in km) and (al_wrap((i + 1)) < n)):
            nx = al_vec_ref(v, al_wrap((i + 1)))
            rt = km.get(pos_m.get(i))
            return xa_be_a64_ab_emit(v, al_wrap((i + 2)), n, ins_pos, pins, km, pos_m, cons([head(nx), nth(1, nx), rt, nth(3, nx), nth(4, nx)], a0))
        else:
            return xa_be_a64_ab_emit(v, al_wrap((i + 1)), n, ins_pos, pins, km, pos_m, cons(al_vec_ref(v, i), a0))

# Hoist repeated `add/sub x16, arg, #disp` in frameless call-free functions into unused caller-saved `x9..x15` (100% veneer-safe).
def xa_be_a64_pp_hoist_arg_base(ir, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p):
    v = xa_air_list_to_vec(ir)
    n = al_len(v)
    ipos = xa_be_a64_ab_ins_pos(v, n)
    if ((n < 8) or (ipos < 0)):
        return ir
    else:
        sc = xa_be_a64_ab_scan(v, 0, n, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, 0, {}, {}, {}, {}, None)
        if (sc is None):
            return ir
        else:
            ix = xa_be_a64_lh_index(v, 0, n, {}, {})
            as_ = xa_be_a64_ab_assign(reverse(nth(5, sc)), nth(0, sc), nth(1, sc), nth(2, sc), v, n, head(ix), 9, {}, None)
            km = head(as_)
            pins = tail(as_)
            if (pins is None):
                return ir
            else:
                return xa_be_a64_ab_emit(v, 0, n, ipos, pins, km, nth(4, sc), None)

# Fold paired `movz`/`movn` constants (`a`, `b` differing by `-a`, `~a`, or `a+1`) + `csel` into `csneg`/`csinv`/`csinc`, or nil.
# local
def xa_be_a64_peep_fold_csel_imm_op(ins, o0, csel):
    op0 = head(ins)
    op1 = head(o0)
    a = nth(1, ins)
    v = nth(2, ins)
    sh0 = nth(3, ins)
    b = nth(1, o0)
    v2 = nth(2, o0)
    sh1 = nth(3, o0)
    dst = nth(1, csel)
    r1 = nth(2, csel)
    r2 = nth(3, csel)
    cc = nth(4, csel)
    if (not ((a >= 0) and
        (a <= 25) and
        (b >= 0) and
        (b <= 25) and
        (not al_num_eq(a, b)) and
        al_equal(sh0, 0) and
        al_equal(sh1, 0) and
        (xa_be_a64_cc_code(cc) < 14))):
        return None
    else:
        cop = (sym("csneg") if (al_eq(op0, sym("movz")) and
            al_eq(op1, sym("movn")) and
            (v > 0) and
            al_num_eq(v2, al_wrap((v - 1)))) else (sym("csinv") if (al_eq(op0, sym("movz")) and al_eq(op1, sym("movn")) and al_num_eq(v2, v)) else (sym("csinc") if (al_eq(op0, sym("movz")) and al_eq(op1, sym("movz")) and al_num_eq(v2, al_wrap((v + 1)))) else (sym("csneg") if (al_eq(op0, sym("movn")) and al_eq(op1, sym("movz")) and al_num_eq(v2, al_wrap((v + 1)))) else (sym("csinv") if (al_eq(op0, sym("movn")) and al_eq(op1, sym("movz")) and al_num_eq(v2, v)) else (sym("csinc") if (al_eq(op0, sym("movn")) and
            al_eq(op1, sym("movn")) and
            (v > 0) and
            al_num_eq(v2, al_wrap((v - 1)))) else None))))))
        if (cop is None):
            return None
        elif (al_equal(r1, a) and al_equal(r2, b)):
            return [cop, dst, a, a, cc]
        elif (al_equal(r1, b) and al_equal(r2, a)):
            return [cop, dst, a, a, xa_be_a64_invert_cc(cc)]
        else:
            return None

# Fold 3/4-insn `neg-r`/`mvn-r`/`add-i 1` + pure `cmp` + `csel` and paired `movz`/`movn` + `[pure cmp]` + `csel` into `csneg`/`csinv`/`csinc`.
def xa_be_a64_peep_fold_csel_fuse3(ins, out, lout):
    op = head(ins)
    o0 = head(out)
    o1 = head(tail(out))
    tail_out = tail(tail(out))
    tail_lout = tail(tail(lout))
    laft = head(tail(lout))
    if (al_eq(op, sym("neg-r")) or al_eq(op, sym("mvn-r")) or al_eq(op, sym("add-i"))):
        d = nth(1, ins)
        if ((d >= 0) and
            (d <= 25) and
            al_truthy(xa_be_a64_peep_pure_cmp_p(head(o0))) and
            al_eq(head(o1), sym("csel")) and
            al_num_eq((xa_be_a64_peep_live_ud(o0, 0, 0, None) & xa_be_a64_peep_gbit(d)), 0) and
            (al_equal(nth(1, o1), d) or al_num_eq((laft & xa_be_a64_peep_gbit(d)), 0))):
            fused = xa_be_a64_peep_fold_csel_op(ins, o1)
            if (fused is None):
                return None
            else:
                return [sym("cselcmp"), o0, fused, tail_out, tail_lout, laft]
        else:
            return None
    elif ((al_eq(op, sym("movz")) or al_eq(op, sym("movn"))) and
        (al_eq(head(o0), sym("movz")) or al_eq(head(o0), sym("movn")))):
        b = nth(1, o0)
        if ((b >= 0) and
            (b <= 25) and
            al_eq(head(o1), sym("csel")) and
            (al_equal(nth(1, o1), b) or al_num_eq((laft & xa_be_a64_peep_gbit(b)), 0))):
            fused = xa_be_a64_peep_fold_csel_imm_op(ins, o0, o1)
            if (fused is None):
                return None
            else:
                return [sym("cselimm"), ins, fused, tail_out, tail_lout, laft]
        elif ((b >= 0) and
            (b <= 25) and
            al_truthy(xa_be_a64_peep_pure_cmp_p(head(o1))) and
            pairp(tail_out) and
            al_eq(head(head(tail_out)), sym("csel")) and
            al_num_eq((xa_be_a64_peep_live_ud(o1, 0, 0, None) & xa_be_a64_peep_gbit(b)), 0) and
            al_truthy((
                lambda o2, l_aft2:
                    (al_equal(nth(1, o2), b) or al_bool(al_num_eq((l_aft2 & xa_be_a64_peep_gbit(b)), 0)))
            )(head(tail_out), head(tail_lout)))):
            o2 = head(tail_out)
            fused = xa_be_a64_peep_fold_csel_imm_op(ins, o0, o2)
            if (fused is None):
                return None
            else:
                l_aft2 = head(tail_lout)
                ud2 = xa_be_a64_peep_live_ud(fused, 0, 0, None)
                l_bef2 = ((l_aft2 & (536870911 ^ (ud2 >> 29))) | (ud2 & 536870911))
                return [sym("cselimm4"), ins, o1, cons(fused, tail(tail_out)), tail_lout, l_bef2]
        else:
            return None
    else:
        return None

