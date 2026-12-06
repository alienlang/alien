# [Alien pure view (python) | 14 fns, 0 structs | 0 effectful]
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Element kind name string for packed vector kind tag ('f64 'f32 'i64 'i32 'u8).
def xa_air_h2l_tvec_kind_str(ek):
    if al_eq(ek, sym("f64")):
        return "f64-vec"
    elif al_eq(ek, sym("f32")):
        return "f32-vec"
    elif al_eq(ek, sym("i64")):
        return "i64-vec"
    elif al_eq(ek, sym("i32")):
        return "i32-vec"
    elif al_eq(ek, sym("u8")):
        return "u8-vec"
    else:
        return None

# Packed vector runtime subtag for element kind tag ('f64 'f32 'i64 'i32 'u8).
def xa_air_h2l_tvec_subtag(ek):
    if al_eq(ek, sym("f64")):
        return 56
    elif al_eq(ek, sym("f32")):
        return 88
    elif al_eq(ek, sym("i64")):
        return 136
    elif al_eq(ek, sym("i32")):
        return 184
    elif al_eq(ek, sym("u8")):
        return 248
    else:
        return 0

# Packed vector element byte stride for element kind tag ('f64 'f32 'i64 'i32 'u8).
def xa_air_h2l_tvec_scale(ek):
    if (al_eq(ek, sym("f64")) or al_eq(ek, sym("i64"))):
        return 8
    elif (al_eq(ek, sym("f32")) or al_eq(ek, sym("i32"))):
        return 4
    else:
        return 1

# Packed vector raw AIR element type string for element kind tag ('f64 'f32 'i64 'i32 'u8).
def xa_air_h2l_tvec_ety(ek):
    if al_eq(ek, sym("f64")):
        return "f64"
    elif al_eq(ek, sym("f32")):
        return "f32"
    elif al_eq(ek, sym("i64")):
        return "i64"
    elif al_eq(ek, sym("i32")):
        return "i32"
    else:
        return "i8"

# True when element kind tag produces a boxed/unboxed f64 result ('f64 or 'f32).
def xa_air_h2l_tvec_float_p(ek):
    return (al_eq(ek, sym("f64")) or al_eq(ek, sym("f32")))

# Packed vector kind tag for certified affine FBIP setter routine name, else nil.
def xa_air_h2l_packed_set_kind(cname):
    if al_equal(cname, "rt_fbip_i64_vec_set"):
        return sym("i64")
    elif al_equal(cname, "rt_fbip_f64_vec_set"):
        return sym("f64")
    elif al_equal(cname, "rt_fbip_i32_vec_set"):
        return sym("i32")
    elif al_equal(cname, "rt_fbip_f32_vec_set"):
        return sym("f32")
    elif al_equal(cname, "rt_fbip_u8_vec_set"):
        return sym("u8")
    else:
        return None

# Packed vector kind name for explicit `rt_b_*_vec_len` routine name, else nil.
def xa_air_h2l_tvec_len_kind(cname):
    if al_equal(cname, "rt_b_i64_vec_len"):
        return "i64-vec"
    elif al_equal(cname, "rt_b_f64_vec_len"):
        return "f64-vec"
    elif al_equal(cname, "rt_b_i32_vec_len"):
        return "i32-vec"
    elif al_equal(cname, "rt_b_f32_vec_len"):
        return "f32-vec"
    elif al_equal(cname, "rt_b_u8_vec_len"):
        return "u8-vec"
    else:
        return None

# Typed element read lowered by `xa-air-h2l-emit-tvec-ref`: 'f64/'f32/'i64/'i32/'u8 for an explicit
# typed vector reader or `at` on a vector of known typed-vector kind, else nil.
def xa_air_h2l_tvec_ref_kind(cname, args, orig_args, dsts, attrs, kmap, valtbl):
    if (not ((al_equal(cname, "rt_b_at") or
            al_equal(cname, "rt_b_f64_vec_ref") or
            al_equal(cname, "rt_b_i64_vec_ref") or
            al_equal(cname, "rt_b_i32_vec_ref") or
            al_equal(cname, "rt_b_f32_vec_ref") or
            al_equal(cname, "rt_b_u8_vec_ref")) and
        al_num_eq(xa_list_len(args), 3) and
        pairp(dsts) and
        (tail(dsts) is None) and
        (not (nth(0, head(dsts)) is None)) and
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) and
        al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val") and
        al_equal(xa_air_v_op_type(nth(2, args), valtbl), "val"))):
        return None
    elif al_equal(cname, "rt_b_f64_vec_ref"):
        return sym("f64")
    elif al_equal(cname, "rt_b_f32_vec_ref"):
        return sym("f32")
    elif al_equal(cname, "rt_b_i64_vec_ref"):
        return sym("i64")
    elif al_equal(cname, "rt_b_i32_vec_ref"):
        return sym("i32")
    elif al_equal(cname, "rt_b_u8_vec_ref"):
        return sym("u8")
    else:
        ak1h = xa_air_v_get_attr(attrs, "k1")
        ak1 = (None if (ak1h is None) else tail(ak1h))
        if al_truthy(xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "f64-vec")):
            return sym("f64")
        elif al_truthy(xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "f32-vec")):
            return sym("f32")
        elif al_truthy(xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "i64-vec")):
            return sym("i64")
        elif al_truthy(xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "i32-vec")):
            return sym("i32")
        elif al_truthy(xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "u8-vec")):
            return sym("u8")
        else:
            return None

# Emit the raw element load (constant offset or indexed SIB) for a packed typed vector read.
# local
def xa_air_h2l_tvec_load_raw(ek, x_op, ui_op, const_k, st):
    ety = xa_air_h2l_tvec_ety(ek)
    sc = xa_air_h2l_tvec_scale(ek)
    if (not (const_k is None)):
        return xa_air_h2l_emit_fresh(
            ety,
            "l.load",
            [[sym("imm-type"), ety], x_op, [sym("imm-i"), al_wrap((11 + al_wrap((sc * const_k))))]],
            st
        )
    else:
        return xa_air_h2l_emit_fresh(
            ety,
            "l.loadx",
            [[sym("imm-type"), ety], x_op, ui_op, [sym("imm-i"), sc], [sym("imm-i"), 11]],
            st
        )

# Lower an element read of a packed typed vector inline: fixnum index, unsigned bounds check
# against count at +3, raw element load at +11. Float elements ('f64/'f32) join unboxed into
# `f64-unbox-map`; narrow integers ('i32/'u8) sign/zero-extend directly to fixnums without an
# overflow branch.
def xa_air_h2l_emit_tvec_ref(ek, rtn, x_op, i_op, known, const_k, known_fix, inb, dst, facts, attrs, st):
    if (al_truthy(inb) and
        al_truthy(known) and
        (not (const_k is None)) and
        (not al_eq(ek, sym("i64")))):
        er = xa_air_h2l_tvec_load_raw(ek, x_op, None, const_k, st)
        if al_eq(ek, sym("f64")):
            return tail(xa_air_h2l_box_f64_to(head(er), dst, facts, attrs, tail(er)))
        elif al_eq(ek, sym("f32")):
            wr = xa_air_h2l_emit_fresh("f64", "l.cvt.f64.f32", [[sym("var"), head(er)]], tail(er))
            return tail(xa_air_h2l_box_f64_to(head(wr), dst, facts, attrs, tail(wr)))
        else:
            extop = ("l.zext" if al_eq(ek, sym("u8")) else "l.sext")
            xr = xa_air_h2l_emit_fresh("i64", extop, [[sym("imm-type"), "i64"], [sym("var"), head(er)]], tail(er))
            sr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(xr)], [sym("imm-i"), 3]], tail(xr))
            return xa_air_h2l_emit_dst(dst, "val", "l.fix.word", [[sym("var"), head(sr)]], [["tag0", True]], tail(sr))
    else:
        return xa_air_h2l_emit_tvec_ref_chk(ek, rtn, x_op, i_op, known, const_k, known_fix, inb, dst, facts, attrs, st)

# Finish the checked element read once the raw lane value `er` has been loaded.
# local
def xa_air_h2l_tvec_ref_finish(ek, rtn, x_op, i_op, er, sblk, jblk, src, dst, facts, attrs, st):
    if al_truthy(xa_air_h2l_tvec_float_p(ek)):
        fr = (
            xa_air_h2l_emit_fresh("f64", "l.cvt.f64.f32", [[sym("var"), head(er)]], st)
            if al_eq(ek, sym("f32"))
            else cons(head(er), st)
        )
        st4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(fr)], src), tail(fr))
        st5 = xa_air_h2l_open_blk(sblk, None, ["cold"], st4)
        svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), rtn], x_op, i_op], st5)
        uvr = xa_air_h2l_emit_fresh(
            "f64",
            "call.rt",
            [[sym("imm-sym"), "rt_f64_unbox"], [sym("var"), head(svr)]],
            tail(svr)
        )
        st6 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(uvr)], src), tail(uvr))
        fvr = xa_air_h2l_fresh_val(st6)
        st7 = xa_air_h2l_open_blk(jblk, [[head(fvr), "f64", None]], None, tail(fvr))
        return tail(xa_air_h2l_box_f64_to(head(fvr), dst, facts, attrs, st7))
    elif (al_eq(ek, sym("i32")) or al_eq(ek, sym("u8"))):
        extop = ("l.zext" if al_eq(ek, sym("u8")) else "l.sext")
        xr = xa_air_h2l_emit_fresh("i64", extop, [[sym("imm-type"), "i64"], [sym("var"), head(er)]], st)
        sxr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(xr)], [sym("imm-i"), 3]], tail(xr))
        fwr = xa_air_h2l_emit_fresh_attrs(
            "val",
            "l.fix.word",
            [[sym("var"), head(sxr)]],
            [["tag0", True]],
            tail(sxr)
        )
        st5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(fwr)], src), tail(fwr))
        st6 = xa_air_h2l_open_blk(sblk, None, ["cold"], st5)
        svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), rtn], x_op, i_op], st6)
        st7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(svr)], src), tail(svr))
        return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st7)
    else:
        sxr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(er)], [sym("imm-i"), 3]], st)
        bxr = xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(sxr)], [sym("imm-i"), 3]], tail(sxr))
        okr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(bxr)], [sym("var"), head(er)]], tail(bxr))
        bro = xa_air_h2l_fresh_blk(tail(okr))
        st4 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_air_h2l_open_blk(head(bro), None, None, __th_2)
                )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(okr), head(bro), None, sblk, None, src), __th_1))
        )(tail(bro))
        fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[sym("var"), head(sxr)]], [["tag0", True]], st4)
        st5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(fwr)], src), tail(fwr))
        st6 = xa_air_h2l_open_blk(sblk, None, ["cold"], st5)
        svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), rtn], x_op, i_op], st6)
        st7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(svr)], src), tail(svr))
        return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st7)

# Emit the checked form of a typed element read (`xa-air-h2l-emit-tvec-ref`), skipping only the
# bounds comparison when `inb` proves the constant index is inside the vector's length.
def xa_air_h2l_emit_tvec_ref_chk(ek, rtn, x_op, i_op, known, const_k, known_fix, inb, dst, facts, attrs, st):
    src = xa_air_h2l_st_src(st)
    brs = xa_air_h2l_fresh_blk(st)
    sblk = head(brs)
    brj = xa_air_h2l_fresh_blk(tail(brs))
    jblk = head(brj)
    st1 = (
        tail(brj)
        if al_truthy(known)
        else xa_air_h2l_emit_subtag_guard(x_op, xa_air_h2l_tvec_subtag(ek), sblk, src, tail(brj))
    )
    st2 = (
        st1
        if ((not (const_k is None)) or al_truthy(known_fix))
        else xa_air_h2l_emit_fix_guard(i_op, sblk, src, st1)
    )
    uir = (
        cons([sym("imm-i"), const_k], st2)
        if (not (const_k is None))
        else (
            lambda wir:
                (
                    lambda sr:
                        cons([sym("var"), head(sr)], tail(sr))
                )(xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(wir)], [sym("imm-i"), 3]], tail(wir)))
        )(xa_air_h2l_emit_fresh("i64", "l.val.bits", [i_op], st2))
    )
    ui_op = head(uir)
    bce = (al_bool((not (const_k is None))) if al_truthy(inb) else None)
    st3 = (
        tail(uir)
        if al_truthy(bce)
        else (
            lambda lr:
                (
                    lambda bndr:
                        (
                            lambda brf:
                                (
                                    lambda __th_1:
                                        (
                                            lambda __th_2:
                                                xa_air_h2l_open_blk(head(brf), None, None, __th_2)
                                        )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(bndr), head(brf), None, sblk, None, src), __th_1))
                                )(tail(brf))
                        )(xa_air_h2l_fresh_blk(tail(bndr)))
                )(xa_air_h2l_emit_fresh("b1", "l.ult", [ui_op, [sym("var"), head(lr)]], tail(lr)))
        )(xa_air_h2l_emit_fresh(
                "i64",
                "l.load",
                [[sym("imm-type"), "i64"], x_op, [sym("imm-i"), 3]],
                tail(uir)
            ))
    )
    er = xa_air_h2l_tvec_load_raw(ek, x_op, ui_op, const_k, st3)
    return xa_air_h2l_tvec_ref_finish(ek, rtn, x_op, i_op, er, sblk, jblk, src, dst, facts, attrs, tail(er))

# Unbox/validate lane value `x` for packed setter of kind `ek` and emit `l.storex`.
# local
def xa_air_h2l_emit_packed_set_store(ek, v, i_var, x, known_x, fail, src, st):
    ty = xa_air_h2l_tvec_ety(ek)
    sc = xa_air_h2l_tvec_scale(ek)
    if al_truthy(xa_air_h2l_tvec_float_p(ek)):
        fr = xa_air_h2l_unbox_f64_chk(x, known_x, fail, src, st)
        lane = (
            xa_air_h2l_emit_fresh("f32", "l.cvt.f32.f64", [[sym("var"), head(fr)]], tail(fr))
            if al_eq(ek, sym("f32"))
            else fr
        )
        return xa_air_h2l_emit_facts(
            None,
            "l.storex",
            [
                [sym("imm-type"), ty],
                v,
                [sym("var"), i_var],
                [sym("imm-i"), sc],
                [sym("imm-i"), 11],
                [sym("var"), head(lane)]
            ],
            None,
            None,
            tail(lane)
        )
    else:
        s6 = (st if al_truthy(known_x) else xa_air_h2l_emit_fix_guard(x, fail, src, st))
        xw = xa_air_h2l_emit_fresh("i64", "l.val.bits", [x], s6)
        raw = xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(xw)], [sym("imm-i"), 3]], tail(xw))
        lane = ((
            lambda ok:
                xa_air_h2l_emit_fresh("i8", "l.trunc", [[sym("imm-type"), "i8"], [sym("var"), head(raw)]], ok)
        )(xa_air_h2l_guard("l.ule", [[sym("var"), head(raw)], [sym("imm-i"), 255]], fail, src, tail(raw))) if al_eq(ek, sym("u8")) else ((
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_air_h2l_emit_fresh("i32", "l.trunc", [[sym("imm-type"), "i32"], [sym("var"), head(raw)]], __th_2)
                )(xa_air_h2l_guard("l.le", [[sym("var"), head(raw)], [sym("imm-i"), 2147483647]], fail, src, __th_1))
        )(xa_air_h2l_guard(
                "l.ge",
                [[sym("var"), head(raw)], [sym("imm-i"), -2147483648]],
                fail,
                src,
                tail(raw)
            )) if al_eq(ek, sym("i32")) else raw))
        return xa_air_h2l_emit_facts(
            None,
            "l.storex",
            [
                [sym("imm-type"), ty],
                v,
                [sym("var"), i_var],
                [sym("imm-i"), sc],
                [sym("imm-i"), 11],
                [sym("var"), head(lane)]
            ],
            None,
            None,
            tail(lane)
        )

# Inline certified affine packed vector setters (`rt_fbip_{i64,f64,i32,f32,u8}_vec_set`).
# Checks sandbox != 2, subtag (skipped if `known-v`), in-place ownership via `rt_w1d_vec_writable` (the nursery or
# current arena, or old space outside arenas: the exact test the FBIP routines apply, so large vectors stay inline;
# expanded inline on x86-64, zero privileged TC slot reads in user AIR!), non-negative in-bounds fixnum index, and raw
# lane value (consuming `f64-unbox-map` directly for f64/f32 so box allocation is elided). Cold slow path
# re-boxes elided f64 if needed and delegates to the full FBIP routine for frozen/sandboxed/negative-index/
# fixnum-to-f64/error cases.
def xa_air_h2l_emit_packed_set(ek, args, known_v, known_i, known_x, dst, st):
    v = nth(1, args)
    idx = nth(2, args)
    x = nth(3, args)
    uv_x = (xa_air_h2l_lookup_unboxed_f64(x, st) if al_truthy(xa_air_h2l_tvec_float_p(ek)) else None)
    src = xa_air_h2l_st_src(st)
    slow = xa_air_h2l_fresh_blk(st)
    fail = head(slow)
    join = xa_air_h2l_fresh_blk(tail(slow))
    sb = xa_air_h2l_emit_fresh(
        "i64",
        "l.tc.load",
        [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]],
        tail(join)
    )
    s0 = xa_air_h2l_guard("l.ne", [[sym("var"), head(sb)], [sym("imm-i"), 2]], fail, src, tail(sb))
    s1 = (
        s0
        if al_truthy(known_v)
        else xa_air_h2l_emit_subtag_guard(v, xa_air_h2l_tvec_subtag(ek), fail, src, s0)
    )
    vw = xa_air_h2l_emit_fresh("i64", "l.val.bits", [v], s1)
    obj = xa_air_h2l_emit_fresh("i64", "l.sub", [[sym("var"), head(vw)], [sym("imm-i"), 5]], tail(vw))
    owner = xa_air_h2l_emit_fresh(
        "i64",
        "call.rt",
        [[sym("imm-sym"), "rt_w1d_vec_writable"], [sym("var"), head(obj)]],
        tail(obj)
    )
    s3 = xa_air_h2l_guard("l.ne", [[sym("var"), head(owner)], [sym("imm-i"), 0]], fail, src, tail(owner))
    s4 = (s3 if al_truthy(known_i) else xa_air_h2l_emit_fix_guard(idx, fail, src, s3))
    iw = xa_air_h2l_emit_fresh("i64", "l.val.bits", [idx], s4)
    i = xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(iw)], [sym("imm-i"), 3]], tail(iw))
    lenr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], v, [sym("imm-i"), 3]], tail(i))
    s5 = xa_air_h2l_guard("l.ult", [[sym("var"), head(i)], [sym("var"), head(lenr)]], fail, src, tail(lenr))
    s7 = xa_air_h2l_emit_packed_set_store(ek, v, head(i), x, (known_x if al_truthy(known_x) else al_bool((not (uv_x is None)))), fail, src, s5)
    s8 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(join), [xa_air_v_op_arg1(v)], src), s7)
    s9 = xa_air_h2l_open_blk(fail, None, ["cold"], s8)
    ret = (
        (
            lambda bx:
                xa_air_h2l_emit_fresh("val", "call.rt", [nth(0, args), v, idx, [sym("var"), head(bx)]], tail(bx))
        )(xa_air_h2l_box_f64_to(uv_x, None, None, None, s9))
        if (not (uv_x is None))
        else xa_air_h2l_emit_fresh("val", "call.rt", args, s9)
    )
    s10 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(join), [head(ret)], src), tail(ret))
    return xa_air_h2l_open_blk(head(join), [[dst, "val", None]], None, s10)

